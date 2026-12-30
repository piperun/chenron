import "package:chenron/features/create/link/models/link_entry.dart";
import "package:chenron/features/create/link/services/link_persistence_service.dart";
import "package:chenron/features/settings/service/config_service.dart";
import "package:chenron/features/settings/state/archive_settings.dart";
import "package:chenron/locator.dart";
import "package:chenron/utils/validation/link_validator.dart";
import "package:chenron/utils/validation/tag_validator.dart";
import "package:core/patterns/include_options.dart";
import "package:database/database.dart";
import "package:database/features.dart";
import "package:flutter/foundation.dart";
import "package:signals/signals.dart";

/// A request the extension can't have, with the reason to show the user.
class ExtensionRequestException implements Exception {
  final String message;

  const ExtensionRequestException(this.message);

  @override
  String toString() => "ExtensionRequestException: $message";
}

/// What the browser extension can do, apart from how it gets here.
///
/// The results are sent as JSON. They can hold new fields, but the existing
/// ones must keep their meaning: the extension is updated separately.
class ExtensionApi {
  AppDatabase get _db =>
      locator.get<Signal<AppDatabaseLifecycle>>().value.appDatabase;

  /// Everything needed to file [url]: whether it is saved already, and the
  /// tags and folders on offer, best guess first. [folderIds] are the folders
  /// chosen so far.
  Future<Map<String, Object?>> describePage({
    required String url,
    Set<String> folderIds = const {},
  }) async {
    _checkUrl(url);
    final site = suggestionSiteOf(url);
    final sites = {if (site != null) site};

    final link = await _findLink(url);
    final saved = link == null
        ? null
        : await _db.getLink(
            linkId: link.id,
            includeOptions: const IncludeOptions({AppDataInclude.tags}),
          );
    final savedIn = link == null
        ? const <Folder>[]
        : await _db.getParentFolders(itemId: link.id);
    final tags =
        await _db.getTagSuggestions(sites: sites, folderIds: folderIds);
    final folders = await _db.getFolderSuggestions(sites: sites);
    final defaultFolderId = await _db.getDefaultFolderId();

    return {
      "saved": saved == null
          ? null
          : {
              "tags": [for (final tag in saved.tags) tag.name],
              "folders": [for (final folder in savedIn) _folderJson(folder)],
            },
      "tags": [for (final tag in tags) tag.name],
      "folders": [for (final item in folders) _folderJson(item.folder)],
      "defaultFolderId": defaultFolderId,
    };
  }

  /// Saves [url], or adds [tags] and [folderIds] to it if it is saved already.
  ///
  /// Without folders a new link goes into the default one. Archiving follows
  /// the setting for new links.
  Future<Map<String, Object?>> saveLink({
    required String url,
    Set<String> tags = const {},
    Set<String> folderIds = const {},
  }) async {
    _checkUrl(url);
    final newTags = await _checkTags(tags);
    final folders = await _db.getFoldersByIds(folderIds.toList());
    if (folders.length != folderIds.length) {
      throw const ExtensionRequestException(
          "One of these folders no longer exists.");
    }

    final link = await _findLink(url);
    final destinations = folders.isEmpty && link != null
        ? await _db.getParentFolders(itemId: link.id)
        : folders;

    final savedCount = await LinkPersistenceService().saveLinks(
      entries: [
        LinkEntry(
          key: UniqueKey(),
          url: url,
          tags: newTags.toList(),
          isArchived: link == null && await _archivesNewLinks(),
        ),
      ],
      folderIds: [for (final folder in destinations) folder.id],
    );
    if (savedCount == 0) {
      throw const ExtensionRequestException(
          "There is no folder to save this in. Create one in Chenron first.");
    }

    final savedAs = await _findLink(url);
    final savedIn = await _db.getParentFolders(itemId: savedAs!.id);
    return {
      "folders": [for (final folder in savedIn) _folderJson(folder)],
    };
  }

  Map<String, Object?> _folderJson(Folder folder) =>
      {"id": folder.id, "title": folder.title};

  Future<Link?> _findLink(String url) =>
      (_db.select(_db.links)..where((link) => link.path.equals(url)))
          .getSingleOrNull();

  void _checkUrl(String url) {
    final isWeb = url.startsWith("http://") || url.startsWith("https://");
    if (!isWeb || LinkValidator.validateContent(url) != null) {
      throw const ExtensionRequestException("Chenron can't save this address.");
    }
  }

  /// The tags as they are to be saved. Only new ones have to follow the rules:
  /// an existing tag can come from an import that doesn't.
  Future<Set<String>> _checkTags(Set<String> tags) async {
    final rows =
        await (_db.select(_db.tags)..where((tag) => tag.name.isIn(tags))).get();
    final existing = {for (final tag in rows) tag.name};
    final created = {
      for (final tag in tags.difference(existing)) tag.trim().toLowerCase(),
    };
    final error = TagValidator.validateTags(created.toList());
    if (error != null) throw ExtensionRequestException(error);
    return {...existing, ...created};
  }

  Future<bool> _archivesNewLinks() async {
    final config = await locator.get<ConfigService>().getUserConfig();
    return config != null &&
        ArchiveSettings.fromUserConfig(config.data).archivesNewLinks;
  }
}
