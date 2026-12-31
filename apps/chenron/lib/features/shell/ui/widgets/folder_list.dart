import "dart:math" as math;

import "package:database/database.dart";
import "package:forrest/forrest.dart";
import "package:material_ui/material_ui.dart";

import "package:chenron/features/shell/models/folder_tree.dart";
import "package:chenron/shared/item_display/folder_item_type_ui.dart";
import "package:chenron/shared/navigation/rail_compact_behavior.dart";
import "package:chenron/shared/theme/theme_corners.dart";

/// The folders of the rail, each below the folders it is in.
class FolderList extends StatefulWidget {
  final bool isLoading;
  final List<Folder> folders;

  /// The ids of the folders in a folder, by its id.
  final Map<String, List<String>> subfolderIds;

  /// How much is in a folder, by its id. Rows of folders that aren't in it
  /// show no numbers.
  final Map<String, Map<FolderItemType, int>> counts;
  final String filterTerm;

  /// Which places in the tree are open. A filter leaves it as it is.
  final TreeController<FolderPath> controller;
  final bool isExtended;
  final VoidCallback onToggleExtended;
  final ValueChanged<String> onFolderSelected;

  const FolderList({
    super.key,
    required this.isLoading,
    required this.folders,
    required this.subfolderIds,
    required this.counts,
    required this.filterTerm,
    required this.controller,
    required this.isExtended,
    required this.onToggleExtended,
    required this.onFolderSelected,
  });

  @override
  State<FolderList> createState() => _FolderListState();
}

class _FolderListState extends State<FolderList> {
  static const _indent = 16.0;

  /// The most that rows are moved to the right, however deep the folders go.
  static const _maxIndent = 120.0;

  late final _compactBehavior = RailCompactBehavior(
    isCompact: !widget.isExtended,
    onToggle: widget.onToggleExtended,
  );

  /// Has everything open that leads to a match while there is a filter.
  TreeController<FolderPath>? _matchesController;
  late List<TreeNode<FolderPath>> _roots;
  late Map<String, Folder> _foldersById;
  bool _hasBranches = false;
  int _depth = 0;

  bool get _isFiltering => widget.filterTerm.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    _buildTree();
  }

  @override
  void didUpdateWidget(FolderList oldWidget) {
    super.didUpdateWidget(oldWidget);
    _compactBehavior.update(
      isCompact: !widget.isExtended,
      onToggle: widget.onToggleExtended,
    );
    if (widget.folders != oldWidget.folders ||
        widget.subfolderIds != oldWidget.subfolderIds ||
        widget.counts != oldWidget.counts ||
        widget.filterTerm != oldWidget.filterTerm) {
      _buildTree();
    }
  }

  @override
  void dispose() {
    _compactBehavior.dispose();
    _matchesController?.dispose();
    super.dispose();
  }

  void _buildTree() {
    _foldersById = {for (final folder in widget.folders) folder.id: folder};
    _roots = buildFolderTree(
      folders: widget.folders,
      subfolderIds: widget.subfolderIds,
      counts: widget.counts,
      filter: widget.filterTerm,
    );
    final branches = branchesOf(_roots).toList();
    _hasBranches = branches.isNotEmpty;
    _depth = branches.fold(0, (depth, path) => math.max(depth, path.depth + 1));

    final previous = _matchesController;
    _matchesController =
        _isFiltering ? TreeController(initiallyExpanded: branches) : null;
    // The tree still has the previous one until it is rebuilt.
    if (previous != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => previous.dispose());
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isLoading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }
    if (_roots.isEmpty) {
      return _NoFolders(
        filterTerm: widget.filterTerm,
        isExtended: widget.isExtended,
      );
    }

    final colorScheme = Theme.of(context).colorScheme;
    // Without folders in folders there is nothing to open, and no need for
    // the space the arrows take.
    final disclosure = _hasBranches
        ? TreeDisclosurePlacement.leading
        : TreeDisclosurePlacement.none;
    return Tree<FolderPath>(
      roots: _roots,
      controller: _matchesController ?? widget.controller,
      onSelected: (path) => widget.onFolderSelected(path.folderId),
      compactBehavior: _compactBehavior,
      // The rail around it has the button for it, and the line to the page.
      headerBuilder: (_, __) => const SizedBox.shrink(),
      showDivider: false,
      disclosurePlacement: disclosure,
      compactDisclosurePlacement: disclosure,
      disclosureSkipsTraversal: true,
      motion: const TreeMotion(
        widthDuration: Duration.zero,
        widthCurve: Curves.linear,
        branchDuration: Duration(milliseconds: 160),
        branchCurve: Curves.easeOutCubic,
        disclosureDuration: Duration(milliseconds: 160),
        disclosureCurve: Curves.easeInOutCubic,
      ),
      layout: TreeLayout(
        expandedWidth: 280,
        compactWidth: 72,
        indent: math.min(_indent, _maxIndent / math.max(_depth, 1)),
        compactIndent: 0,
        expandedViewportPadding: const EdgeInsets.all(6),
        compactViewportPadding: const EdgeInsets.all(6),
      ),
      buttonStyle: TreeButtonStyle(
        foregroundColor: colorScheme.onSurface,
        expandedPadding: const EdgeInsets.symmetric(horizontal: 8),
        labelStyle: const TextStyle(fontSize: 14),
        shape: RoundedRectangleBorder(borderRadius: context.cardRadius),
        branches: TreeBranchStyle(
          color: colorScheme.onSurface.withValues(alpha: 0.25),
          disclosureExtent: 28,
        ),
      ),
      contentBuilder: (context, node, isCompact) {
        final folderId = node.value.folderId;
        return _FolderRow(
          title: node.label,
          color: switch (_foldersById[folderId]?.color) {
            final color? => Color(color),
            null => colorScheme.primary,
          },
          counts: widget.counts[folderId] ?? const {},
          isCompact: isCompact,
          isNested: node.value.depth > 0,
        );
      },
    );
  }
}

class _NoFolders extends StatelessWidget {
  final String filterTerm;
  final bool isExtended;

  const _NoFolders({required this.filterTerm, required this.isExtended});

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    return Center(
      child: isExtended
          ? Text(
              filterTerm.isEmpty
                  ? "No folders yet.\nCreate one to get started."
                  : "No folders match '$filterTerm'",
              textAlign: TextAlign.center,
              style: TextStyle(color: color),
            )
          : Tooltip(
              message: filterTerm.isEmpty ? "No folders" : "No matches",
              child: Icon(Icons.folder_off_outlined, color: color),
            ),
    );
  }
}

class _FolderRow extends StatelessWidget {
  static const _height = 40.0;

  /// Narrower rows are for the title alone.
  static const _minWidthWithCounts = 150.0;

  final String title;
  final Color color;
  final Map<FolderItemType, int> counts;
  final bool isCompact;
  final bool isNested;

  const _FolderRow({
    required this.title,
    required this.color,
    required this.counts,
    required this.isCompact,
    required this.isNested,
  });

  @override
  Widget build(BuildContext context) {
    if (isCompact) {
      return SizedBox(
        height: _height,
        child: Icon(Icons.folder, size: isNested ? 16 : 22, color: color),
      );
    }
    return SizedBox(
      height: _height,
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          children: [
            Icon(Icons.folder, size: 16, color: color),
            const SizedBox(width: 8),
            Expanded(child: Text(title, overflow: TextOverflow.ellipsis)),
            if (constraints.maxWidth >= _minWidthWithCounts)
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: constraints.maxWidth / 2),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    children: [
                      for (final type in FolderItemType.values)
                        if (counts[type] case final count? when count > 0)
                          _CountBadge(icon: type.icon, count: count),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// In the colour of the row's text, which is readable in every theme and on
/// every row.
class _CountBadge extends StatelessWidget {
  final IconData icon;
  final int count;

  const _CountBadge({required this.icon, required this.count});

  @override
  Widget build(BuildContext context) {
    final color = DefaultTextStyle.of(context).style.color!;
    return Container(
      margin: const EdgeInsets.only(left: 4),
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: context.buttonRadius,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: color),
          const SizedBox(width: 2),
          Text(
            "$count",
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
