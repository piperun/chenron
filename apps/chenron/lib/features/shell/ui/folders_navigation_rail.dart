import "dart:async";
import "package:app_logger/app_logger.dart";
import "package:material_ui/material_ui.dart";
import "package:database/database.dart";
import "package:database/features.dart";
import "package:chenron/locator.dart";
import "package:chenron/utils/safe_async.dart";
import "package:forrest/forrest.dart";
import "package:signals/signals.dart";

import "package:chenron/features/shell/models/folder_tree.dart";
import "package:chenron/features/shell/ui/sections/navigation_section.dart";
import "package:chenron/features/shell/ui/widgets/rail_header.dart";
import "package:chenron/features/shell/ui/widgets/rail_quota_bar.dart";
import "package:chenron/features/shell/ui/widgets/rail_filter.dart";
import "package:chenron/features/shell/ui/widgets/folder_list.dart";
import "package:chenron/features/shell/ui/widgets/rail_bottom_section.dart";

/// A navigation rail that displays folders with filtering, quota management,
/// and plan information.
///
/// Supports both extended (280px) and collapsed (72px) states.
/// Feature flags control visibility of sync-related and premium features.
class FoldersNavigationRail extends StatefulWidget {
  /// Which folders show the folders in them.
  final TreeController<FolderPath> openFolders;
  final void Function(String folderId) onFolderSelected;
  final bool isExtended;
  final VoidCallback onToggleExtended;
  final VoidCallback onAddPressed;
  final NavigationSection currentSection;
  final void Function(NavigationSection) onSectionSelected;

  // Feature flags for premium/sync features
  final bool showSyncFeatures;
  final bool showPlanInfo;
  final bool showQuotaBar;

  const FoldersNavigationRail({
    super.key,
    required this.openFolders,
    required this.onFolderSelected,
    required this.isExtended,
    required this.onToggleExtended,
    required this.onAddPressed,
    required this.currentSection,
    required this.onSectionSelected,
    this.showSyncFeatures = false,
    this.showPlanInfo = false,
    this.showQuotaBar = false,
  });

  @override
  State<FoldersNavigationRail> createState() => _FoldersNavigationRailState();
}

class _FoldersNavigationRailState extends State<FoldersNavigationRail> {
  String _filterTerm = "";
  // Fast path — folder rows without counts. Populated by the first
  // `select(folders).watch()` emission, which is cheap because it
  // skips the count aggregation join.
  List<Folder> _folderRows = const <Folder>[];
  // Slow path — per-folder counts, populated when the
  // `watchFoldersWithItemCounts` stream catches up. Indexed by folder
  // ID; absent ids render with no badges (the FolderList row already
  // hides badges when the count is 0).
  Map<String, Map<FolderItemType, int>> _countsById =
      const <String, Map<FolderItemType, int>>{};
  // Null until known. The rail waits for it, so that folders don't jump
  // from a flat list to their place in the tree.
  Map<String, List<String>>? _subfolderIds;
  bool _isLoading = true;
  StreamSubscription<List<Folder>>? _foldersSubscription;
  StreamSubscription<Map<String, List<String>>>? _subfoldersSubscription;
  StreamSubscription<List<FolderItemCounts>>? _countsSubscription;

  @override
  void initState() {
    super.initState();
    _watchFolders();
  }

  @override
  void dispose() {
    unawaited(_foldersSubscription?.cancel());
    unawaited(_subfoldersSubscription?.cancel());
    unawaited(_countsSubscription?.cancel());
    super.dispose();
  }

  void _watchFolders() {
    final AppDatabase appDb;
    try {
      appDb = locator.get<Signal<AppDatabaseLifecycle>>().value.appDatabase;
    } catch (e, s) {
      loggerGlobal.severe("FoldersNavigationRail",
          "Locator missing AppDatabaseLifecycle", e, s);
      // Runs synchronously in initState (before first build), so assigning
      // the field directly is enough — no setState required.
      _isLoading = false;
      return;
    }

    // Fast path: bare folder rows. This stream's first emission is
    // a `SELECT * FROM folders` with no joins — fast even on cold
    // SQLite + drift statement caches, so the rail paints folder
    // titles on first frame.
    _foldersSubscription = safeWatch<List<Folder>>(
      appDb.select(appDb.folders).watch(),
      tag: "FoldersNavigationRail.folders",
      onData: (rows) {
        if (mounted) {
          setState(() {
            _folderRows = rows;
            _isLoading = false;
          });
        }
      },
      onUiError: (_) {
        if (mounted) setState(() => _isLoading = false);
      },
    );

    _subfoldersSubscription = safeWatch<Map<String, List<String>>>(
      appDb.watchSubfolderIds(),
      tag: "FoldersNavigationRail.subfolders",
      onData: (subfolderIds) {
        if (mounted) setState(() => _subfolderIds = subfolderIds);
      },
      onUiError: (_) {
        if (mounted) setState(() => _subfolderIds ??= const {});
      },
    );

    // Slow path: per-type counts. Joins folders × items with a
    // GROUP BY aggregate — heavier, but its result is only used to
    // populate the badges. Coming in after the titles already
    // rendered, so the latency isn't on the critical first-paint
    // path.
    _countsSubscription = safeWatch<List<FolderItemCounts>>(
      appDb.watchFoldersWithItemCounts(),
      tag: "FoldersNavigationRail.counts",
      onData: (counts) {
        if (mounted) {
          setState(() {
            _countsById = <String, Map<FolderItemType, int>>{
              for (final c in counts) c.id: c.counts,
            };
          });
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: widget.isExtended ? 280 : 72,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          border: Border(
            right: BorderSide(
              color: Theme.of(context).dividerColor,
              width: 1,
            ),
          ),
        ),
        child: Column(
          children: [
            RailHeader(
              isExtended: widget.isExtended,
              onToggleExtended: widget.onToggleExtended,
              currentSection: widget.currentSection,
              onSectionSelected: widget.onSectionSelected,
            ),
            if (widget.showQuotaBar)
              RailQuotaBar(isExtended: widget.isExtended),
            RailFilter(
              isExtended: widget.isExtended,
              onFilterChanged: (value) {
                setState(() {
                  _filterTerm = value;
                });
              },
            ),
            Expanded(
              child: FolderList(
                isLoading: _isLoading || _subfolderIds == null,
                folders: _folderRows,
                subfolderIds: _subfolderIds ?? const {},
                counts: _countsById,
                filterTerm: _filterTerm,
                controller: widget.openFolders,
                isExtended: widget.isExtended,
                onToggleExtended: widget.onToggleExtended,
                onFolderSelected: widget.onFolderSelected,
              ),
            ),
            RailBottomSection(
              showPlanInfo: widget.showPlanInfo,
              isExtended: widget.isExtended,
              onAddPressed: widget.onAddPressed,
            ),
          ],
        ),
      ),
    );
  }
}
