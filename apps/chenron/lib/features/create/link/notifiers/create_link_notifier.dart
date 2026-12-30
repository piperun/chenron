import "package:flutter/foundation.dart";
import "dart:async";
import "package:database/features.dart";
import "package:http/http.dart" as http;
import "package:signals/signals.dart";
import "package:chenron/features/create/link/models/link_entry.dart";
import "package:chenron/features/create/link/services/url_validator_service.dart";
import "package:app_logger/app_logger.dart";

enum InputMode { single, bulk }

class CreateLinkNotifier {
  final Signal<InputMode> _inputMode = signal(InputMode.single);
  final Signal<List<LinkEntry>> _entries = signal([]);
  final Signal<Set<String>> _globalTags = signal({});
  final Signal<List<String>> _selectedFolderIds = signal([]);
  final Signal<bool> _isArchiveMode = signal(false);

  /// Entries whose folders were changed individually.
  final Set<Key> _hasOwnFolders = {};

  /// Entries whose archiving was switched individually.
  final Set<Key> _hasOwnArchiving = {};

  /// True once [dispose] has run. `_validateEntry` may still be awaiting
  /// network IO when the notifier is torn down (e.g. test tearDown firing
  /// before `Future.wait` resolves) — in that window we must not write to
  /// the signals or read their values, or signals_core asserts that the
  /// signal "was written after being disposed".
  bool _disposed = false;

  late final Computed<bool> hasEntries = computed(() => _entries.value.isNotEmpty);

  /// The sites of all entries, see [suggestionSiteOf]. Keeps its identity
  /// while they stay the same, so validation progress doesn't notify.
  late final Computed<Set<String>> sites = computed(() {
    final current = _entries.value
        .map((e) => _siteByUrl.putIfAbsent(e.url, () => suggestionSiteOf(e.url)))
        .nonNulls
        .toSet();
    return setEquals(current, _lastSites) ? _lastSites : _lastSites = current;
  });
  final Map<String, String?> _siteByUrl = {};
  Set<String> _lastSites = {};

  InputMode get inputMode => _inputMode.value;
  List<LinkEntry> get entries => List.unmodifiable(_entries.value);
  Set<String> get globalTags => Set.unmodifiable(_globalTags.value);
  List<String> get selectedFolderIds => List.unmodifiable(_selectedFolderIds.value);
  bool get isArchiveMode => _isArchiveMode.value;

  void setInputMode(InputMode mode) {
    if (_inputMode.value != mode) {
      _inputMode.value = mode;
    }
  }

  /// Changes whether links are archived by default. Prepared links follow
  /// along, except those that were switched one by one.
  void setArchiveMode({required bool value}) {
    if (_isArchiveMode.value == value) return;
    _isArchiveMode.value = value;
    if (_entries.value.isEmpty) return;
    _entries.value = [
      for (final entry in _entries.value)
        _hasOwnArchiving.contains(entry.key)
            ? entry
            : entry.copyWith(isArchived: value),
    ];
  }

  /// Changes the folders links go to by default. Prepared links follow along,
  /// except those whose folders were edited one by one.
  void setSelectedFolders(List<String> folderIds) {
    _selectedFolderIds.value = folderIds;
    if (_entries.value.isEmpty) return;
    _entries.value = [
      for (final entry in _entries.value)
        _hasOwnFolders.contains(entry.key)
            ? entry
            : entry.copyWith(folderIds: _defaultFolderIds()),
    ];
  }

  List<String> _defaultFolderIds() => _selectedFolderIds.value.isEmpty
      ? [defaultFolderPlaceholder]
      : List.of(_selectedFolderIds.value);

  void addGlobalTag(String tag) {
    final cleanTag = tag.trim().toLowerCase();
    if (cleanTag.isNotEmpty && !_globalTags.value.contains(cleanTag)) {
      _globalTags.value = {..._globalTags.value, cleanTag};
    }
  }

  void removeGlobalTag(String tag) {
    if (_globalTags.value.contains(tag)) {
      _globalTags.value = Set.from(_globalTags.value)..remove(tag);
    }
  }

  void clearGlobalTags() {
    if (_globalTags.value.isNotEmpty) {
      _globalTags.value = {};
    }
  }

  /// Adds a new entry and optionally validates it.
  /// Returns false if the URL already exists in the entries list.
  ///
  /// Global tags are NOT merged into [LinkEntry.tags] — they live on the
  /// notifier and are merged at render and persist time so they apply to
  /// every entry regardless of when the tag or entry was added.
  bool addEntry({
    required String url,
    List<String>? tags,
    bool? isArchived,
    bool validateAsync = true,
  }) {
    final trimmedUrl = url.trim();
    if (_entries.value.any((e) => e.url == trimmedUrl)) {
      return false;
    }

    final entry = LinkEntry(
      key: UniqueKey(),
      url: trimmedUrl,
      tags: tags == null ? const [] : List.of(tags),
      folderIds: _defaultFolderIds(),
      isArchived: isArchived ?? _isArchiveMode.value,
      validationStatus: LinkValidationStatus.pending,
    );

    if (isArchived != null) _hasOwnArchiving.add(entry.key);
    _entries.value = [..._entries.value, entry];

    if (validateAsync) {
      unawaited(_validateEntry(entry.key));
    }
    return true;
  }

  /// Effective tags shown for an entry: per-entry tags + current global tags.
  /// Order: entry tags first, then globals, deduplicated.
  List<String> effectiveTagsFor(LinkEntry entry) {
    if (_globalTags.value.isEmpty) return entry.tags;
    return <String>{...entry.tags, ..._globalTags.value}.toList();
  }

  /// Adds multiple entries (bulk mode) in a single batch.
  /// Returns the number of entries skipped as duplicates.
  int addEntries(List<Map<String, dynamic>> entriesData) {
    loggerGlobal.info("CreateLinkNotifier",
        "Adding ${entriesData.length} entries in bulk mode");

    final existingUrls = _entries.value.map((e) => e.url).toSet();
    final seenUrls = <String>{};
    final newEntries = <LinkEntry>[];
    var skipped = 0;

    for (final data in entriesData) {
      final trimmedUrl = (data["url"] as String).trim();
      if (existingUrls.contains(trimmedUrl) || !seenUrls.add(trimmedUrl)) {
        skipped++;
        continue;
      }

      // Per-entry tags only; globals are merged at render/persist time.
      final inlineTags = (data["tags"] as List<String>?) ?? const [];

      newEntries.add(LinkEntry(
        key: UniqueKey(),
        url: trimmedUrl,
        tags: List.of(inlineTags),
        folderIds: _defaultFolderIds(),
        isArchived: _isArchiveMode.value,
        validationStatus: LinkValidationStatus.pending,
      ));
    }

    if (newEntries.isNotEmpty) {
      // Single signal update instead of one per entry
      _entries.value = [..._entries.value, ...newEntries];

      loggerGlobal.info("CreateLinkNotifier",
          "Starting validation for ${newEntries.length} entries");
      unawaited(validateAllEntries(parallel: true));
    }

    if (skipped > 0) {
      loggerGlobal.info("CreateLinkNotifier",
          "Skipped $skipped duplicate URL(s)");
    }

    return skipped;
  }

  /// Updates an existing entry
  void updateEntry(Key key, LinkEntry updatedEntry) {
    final current = _entries.value;
    final index = current.indexWhere((e) => e.key == key);
    if (index != -1) {
      if (!setEquals(current[index].folderIds.toSet(),
          updatedEntry.folderIds.toSet())) {
        _hasOwnFolders.add(key);
      }
      if (current[index].isArchived != updatedEntry.isArchived) {
        _hasOwnArchiving.add(key);
      }
      final newList = List<LinkEntry>.from(current);
      newList[index] = updatedEntry;
      _entries.value = newList;
    }
  }

  /// Removes an entry
  void removeEntry(Key key) {
    final current = _entries.value;
    final newList = current.where((e) => e.key != key).toList();
    if (newList.length != current.length) {
      _entries.value = newList;
    }
  }

  /// Removes multiple entries
  void removeEntries(List<Key> keys) {
    final keySet = keys.toSet();
    final current = _entries.value;
    final newList = current.where((e) => !keySet.contains(e.key)).toList();
    if (newList.length != current.length) {
      _entries.value = newList;
    }
  }

  /// Clears all entries
  void clearEntries() {
    if (_entries.value.isNotEmpty) {
      _entries.value = [];
    }
  }

  /// Validates a specific entry asynchronously
  ///
  /// Pass [client] when running this as part of a bulk batch — the
  /// caller owns the shared client so the connection pool can be reused
  /// across many URLs. A single call (e.g. revalidation) leaves [client]
  /// null and a throw-away client is used implicitly.
  Future<void> _validateEntry(Key key, {http.Client? client}) async {
    if (_disposed) return;
    final current = _entries.value;
    final index = current.indexWhere((e) => e.key == key);
    if (index == -1) return;

    final entry = current[index];

    loggerGlobal.info(
        "CreateLinkNotifier", "Starting validation for URL: ${entry.url}");

    // Set validating status
    final list1 = List<LinkEntry>.from(current);
    list1[index] = entry.copyWith(
      validationStatus: LinkValidationStatus.validating,
    );
    _entries.value = list1;

    try {
      // Perform validation
      final result =
          await UrlValidatorService.validateUrl(entry.url, client: client);

      // Notifier may have been disposed while the network call was in flight.
      if (_disposed) return;

      loggerGlobal.info("CreateLinkNotifier",
          "Validation completed for ${entry.url}: isValid=${result.isValid}, isReachable=${result.isReachable}, message=${result.message}");

      // Update entry with result (re-find index since list may have changed)
      final latest = _entries.value;
      final updatedIndex = latest.indexWhere((e) => e.key == key);
      if (updatedIndex != -1) {
        LinkValidationStatus status;
        if (!result.isValid) {
          status = LinkValidationStatus.invalid;
          loggerGlobal.warning(
              "CreateLinkNotifier", "URL ${entry.url} is INVALID");
        } else if (!result.isReachable) {
          status = LinkValidationStatus.unreachable;
          loggerGlobal.warning("CreateLinkNotifier",
              "URL ${entry.url} is UNREACHABLE: ${result.message}");
        } else {
          status = LinkValidationStatus.valid;
          loggerGlobal.info("CreateLinkNotifier",
              "URL ${entry.url} is VALID (status code: ${result.statusCode})");
        }

        final list2 = List<LinkEntry>.from(latest);
        list2[updatedIndex] = latest[updatedIndex].copyWith(
          validationStatus: status,
          validationMessage: result.message,
          validationStatusCode: result.statusCode,
        );
        _entries.value = list2;
      }
    } catch (e, stackTrace) {
      if (_disposed) return;
      loggerGlobal.severe("CreateLinkNotifier",
          "Validation error for ${entry.url}: $e", e, stackTrace);

      // Mark as unreachable on error
      final latest = _entries.value;
      final updatedIndex = latest.indexWhere((e) => e.key == key);
      if (updatedIndex != -1) {
        final list3 = List<LinkEntry>.from(latest);
        list3[updatedIndex] = latest[updatedIndex].copyWith(
          validationStatus: LinkValidationStatus.unreachable,
          validationMessage: "Validation error: $e",
        );
        _entries.value = list3;
      }
    }
  }

  /// Validates all entries with a configurable strategy
  ///
  /// Parallel mode uses a single shared [http.Client] and processes
  /// entries in chunks of [UrlValidatorService.defaultConcurrency] — keeps
  /// the bulk-import path from spawning one HTTP client (and one socket
  /// connection) per row.
  Future<void> validateAllEntries({bool parallel = true}) async {
    if (_disposed) return;
    loggerGlobal.info("CreateLinkNotifier",
        "Starting ${parallel ? 'parallel' : 'sequential'} validation for ${_entries.value.length} entries");
    final startTime = DateTime.now();

    final keys = _entries.value.map((e) => e.key).toList(growable: false);

    if (parallel) {
      final client = http.Client();
      try {
        const concurrency = UrlValidatorService.defaultConcurrency;
        for (var i = 0; i < keys.length; i += concurrency) {
          if (_disposed) break;
          final end =
              (i + concurrency < keys.length) ? i + concurrency : keys.length;
          final chunk = keys.sublist(i, end);
          await Future.wait(
              chunk.map((k) => _validateEntry(k, client: client)));
        }
      } finally {
        client.close();
      }
    } else {
      for (final key in keys) {
        if (_disposed) break;
        await _validateEntry(key);
      }
    }

    final duration = DateTime.now().difference(startTime);
    loggerGlobal.info("CreateLinkNotifier",
        "${parallel ? 'Parallel' : 'Sequential'} validation completed in ${duration.inMilliseconds}ms");
  }

  /// Revalidates a specific entry
  Future<void> revalidateEntry(Key key) async {
    await _validateEntry(key);
  }

  /// Gets an entry by key
  LinkEntry? getEntry(Key key) {
    try {
      return _entries.value.firstWhere((e) => e.key == key);
    } catch (e) {
      return null;
    }
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _inputMode.dispose();
    _entries.dispose();
    _globalTags.dispose();
    _selectedFolderIds.dispose();
    _isArchiveMode.dispose();
    hasEntries.dispose();
    sites.dispose();
  }
}
