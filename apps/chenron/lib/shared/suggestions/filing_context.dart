import "dart:async";

import "package:chenron/locator.dart";
import "package:chenron/utils/safe_async.dart";
import "package:database/database.dart";
import "package:database/features.dart";
import "package:flutter/foundation.dart";
import "package:material_ui/material_ui.dart";
import "package:signals/signals_flutter.dart";

/// What is known about the thing being filed. Tag and folder suggestions are
/// ranked by how well they fit it.
@immutable
class FilingContext {
  /// Sites of the links involved, see [suggestionSiteOf].
  final Set<String> sites;

  /// Folders it is going into or already in.
  final Set<String> folderIds;

  const FilingContext({this.sites = const {}, this.folderIds = const {}});

  factory FilingContext.of({
    Iterable<String> urls = const [],
    Iterable<String> folderIds = const [],
  }) =>
      FilingContext(
        sites: urls.map(suggestionSiteOf).nonNulls.toSet(),
        folderIds: folderIds.toSet(),
      );

  @override
  bool operator ==(Object other) =>
      other is FilingContext &&
      setEquals(sites, other.sites) &&
      setEquals(folderIds, other.folderIds);

  @override
  int get hashCode => Object.hash(
        Object.hashAllUnordered(sites),
        Object.hashAllUnordered(folderIds),
      );
}

/// Loads suggestions for [filing] and hands them to [builder], again whenever
/// [filing] changes. Until the first load is done, when it fails, and while
/// [filing] is null, [builder] gets an empty list: suggestions are a
/// convenience and must never stand in the way of typing.
class SuggestionLoader<T> extends StatefulWidget {
  final FilingContext? filing;
  final Future<List<T>> Function(AppDatabase db, FilingContext filing) load;
  final Widget Function(BuildContext context, List<T> suggestions) builder;

  const SuggestionLoader({
    super.key,
    required this.filing,
    required this.load,
    required this.builder,
  });

  @override
  State<SuggestionLoader<T>> createState() => _SuggestionLoaderState<T>();
}

class _SuggestionLoaderState<T> extends State<SuggestionLoader<T>> {
  List<T> _suggestions = const [];

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void didUpdateWidget(SuggestionLoader<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.filing != widget.filing) unawaited(_load());
  }

  Future<void> _load() async {
    final filing = widget.filing;
    if (filing == null) {
      _suggestions = const [];
      return;
    }
    final suggestions = await safeAwait<List<T>>(
      tag: "SuggestionLoader",
      operation: "load suggestions",
      action: () => widget.load(
        locator.get<Signal<AppDatabaseLifecycle>>().value.appDatabase,
        filing,
      ),
      showSnackBarOnError: false,
    );
    // Something newer may have been asked for in the meantime.
    if (!mounted || suggestions == null || filing != widget.filing) return;
    setState(() => _suggestions = suggestions);
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _suggestions);
}
