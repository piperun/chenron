import "package:material_ui/material_ui.dart";
import "package:mood_ui/mood_ui.dart";
import "package:database/models/item.dart";
import "package:chenron/notifiers/item_table_notifier.dart";
import "package:chenron/features/create/link/pages/create_link.dart";
import "package:chenron/features/folder_editor/item_picker/document_picker_sheet.dart";
import "package:chenron/features/folder_editor/item_picker/link_picker_sheet.dart";
import "package:chenron/features/folder_editor/widgets/item_section/item_section.dart";
import "package:chenron/features/folder_editor/widgets/item_section/item_section_content.dart";
import "package:chenron/features/folder_editor/widgets/item_section/item_section_notifier.dart";
import "package:chenron/features/folder_editor/widgets/cells/type_cell.dart";
import "package:chenron/features/folder_editor/widgets/cells/delete_cell.dart";
import "package:chenron/features/folder_editor/notifiers/folder_editor_notifier.dart";
import "package:app_logger/app_logger.dart";
import "package:chenron/shared/errors/error_snack_bar.dart";

/// Widget for displaying and managing folder items in the editor
class FolderItemsSection extends StatefulWidget {
  final String folderId;
  final List<FolderItem> items;
  final FolderEditorNotifier notifier;

  const FolderItemsSection({
    super.key,
    required this.folderId,
    required this.items,
    required this.notifier,
  });

  @override
  State<FolderItemsSection> createState() => _FolderItemsSectionState();
}

class _FolderItemsSectionState extends State<FolderItemsSection> {
  late final ItemTableNotifier _tableNotifier;
  late final ItemSectionNotifier _controller;
  late final List<MoodTableColumn<FolderItem>> _columns;

  @override
  void initState() {
    super.initState();
    _tableNotifier = ItemTableNotifier();
    _controller = ItemSectionNotifier();
    _columns = _buildColumns();

    // Initialize controller with current items
    _controller.updateItems(widget.items);
  }

  @override
  void didUpdateWidget(FolderItemsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.items != oldWidget.items) {
      _controller.updateItems(widget.items);
    }
  }

  @override
  void dispose() {
    _tableNotifier.dispose();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _refreshItems() async {
    try {
      await widget.notifier.loadFolder(widget.folderId);
    } catch (e) {
      if (mounted) {
        showErrorSnackBar(context, e);
      }
    }
  }

  Future<void> _handleAddLink() async {
    // Capture the navigator before the first await so the "Create New"
    // closure never reaches through a BuildContext that may be disposed
    // by the time the sheet resolves.
    final NavigatorState navigator = Navigator.of(context);
    final List<FolderItem>? picked =
        await showModalBottomSheet<List<FolderItem>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => LinkPickerSheet(
        currentFolderItems: widget.items,
        onCreateNew: () async {
          navigator.pop();
          await _navigateToCreateLink(navigator);
        },
      ),
    );

    if (picked != null) {
      for (final FolderItem item in picked) {
        widget.notifier.addItem(item);
      }
    }
  }

  Future<void> _handleAddDocument() async {
    final List<FolderItem>? picked =
        await showModalBottomSheet<List<FolderItem>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DocumentPickerSheet(
        currentFolderItems: widget.items,
      ),
    );

    if (picked != null) {
      for (final FolderItem item in picked) {
        widget.notifier.addItem(item);
      }
    }
  }

  Future<void> _navigateToCreateLink(NavigatorState navigator) async {
    try {
      final folder = widget.notifier.folder.value?.data;
      await navigator.push(
        MaterialPageRoute<void>(
          builder: (context) => CreateLinkPage(
            hideAppBar: true,
            initialFolders: folder != null ? [folder] : null,
            onClose: () => Navigator.pop(context),
            onSaved: () {
              Navigator.pop(context);
            },
          ),
        ),
      );

      // Refresh after navigation completes.
      await _refreshItems();
    } catch (e, stackTrace) {
      loggerGlobal.severe(
          "FolderItemsSection", "Error adding link", e, stackTrace);
      if (mounted) {
        showErrorSnackBar(context, e);
      }
    }
  }

  void _handleDelete(String itemId) {
    if (itemId.isEmpty) return;
    widget.notifier.removeItem(itemId);
  }

  void _handleDeleteSelected() {
    // Only the ones that are shown: the search may hide checked items.
    final itemIdsToRemove = _controller.filteredItems.value
        .where((item) => _tableNotifier.isChecked(_idOf(item)))
        .map((item) => item.id)
        .nonNulls
        .toSet();
    if (itemIdsToRemove.isEmpty) return;

    widget.notifier.removeItems(itemIdsToRemove);
    _tableNotifier.clear();
  }

  static Object _idOf(FolderItem item) => item.id ?? item;

  static final Map<String, Comparable<Object?> Function(FolderItem item)>
      _sortKeys = {
    "type": (item) => item.type.name,
    "title": (item) => ItemSectionNotifier.getTitleFromItem(item).toLowerCase(),
  };

  List<MoodTableColumn<FolderItem>> _buildColumns() {
    return [
      MoodTableColumn(
        id: "type",
        label: "Type",
        width: 128,
        sortable: true,
        cell: (_, item) => TypeCell(type: item.type.name),
      ),
      MoodTableColumn(
        id: "title",
        label: "Title",
        minWidth: 120,
        locked: true,
        sortable: true,
        cell: (_, item) => Text(ItemSectionNotifier.getTitleFromItem(item)),
      ),
      MoodTableColumn(
        id: "actions",
        label: "Actions",
        width: 80,
        // What the button needs.
        minWidth: 64,
        locked: true,
        labelsCells: false,
        cell: (_, item) {
          final itemId = item.id;
          if (itemId == null) return const SizedBox.shrink();
          return DeleteCell(itemId: itemId, onDelete: _handleDelete);
        },
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return ItemSection(
      child: ItemSectionContent(
        controller: _controller,
        onAddLink: _handleAddLink,
        onAddDocument: _handleAddDocument,
        onDeleteSelected: _handleDeleteSelected,
        columns: _columns,
        sortKeys: _sortKeys,
        idOf: _idOf,
        tableNotifier: _tableNotifier,
      ),
    );
  }
}
