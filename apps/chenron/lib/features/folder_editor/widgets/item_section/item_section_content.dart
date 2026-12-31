import "package:chenron/features/folder_editor/widgets/item_section/item_section_toolbar.dart";
import "package:material_ui/material_ui.dart";
import "package:signals/signals_flutter.dart";
import "package:mood_ui/mood_ui.dart";
import "package:database/models/item.dart";
import "package:chenron/notifiers/item_table_notifier.dart";
import "package:chenron/features/folder_editor/widgets/item_section/item_section_notifier.dart";
import "package:chenron/features/folder_editor/widgets/item_table_section/item_table_filter.dart";
import "package:chenron/features/folder_editor/widgets/item_table_section/item_table_view.dart";

class ItemSectionContent extends StatelessWidget {
  final ItemSectionNotifier controller;
  final VoidCallback onAddLink;
  final VoidCallback onAddDocument;
  final VoidCallback onDeleteSelected;
  final List<MoodTableColumn<FolderItem>> columns;
  final Map<String, Comparable<Object?> Function(FolderItem item)> sortKeys;
  final Object Function(FolderItem item) idOf;
  final ItemTableNotifier tableNotifier;

  const ItemSectionContent({
    super.key,
    required this.controller,
    required this.onAddLink,
    required this.onAddDocument,
    required this.onDeleteSelected,
    required this.columns,
    required this.sortKeys,
    required this.idOf,
    required this.tableNotifier,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Toolbar
        SignalBuilder(
            builder: (context) => ItemSectionToolbar(
                  items: controller.filteredItems.value,
                  hasSelectedRows: controller.filteredItems.value
                      .any((item) => tableNotifier.isChecked(idOf(item))),
                  onAddLink: onAddLink,
                  onAddDocument: onAddDocument,
                  onDeleteSelected: onDeleteSelected,
                )),

        const SizedBox(height: 12),

        // Search filter (conditionally shown)
        SignalBuilder(builder: (context) {
          if (controller.allItems.value.isNotEmpty) {
            return Column(
              children: [
                ItemTableFilter(controller: controller),
                const SizedBox(height: 12),
              ],
            );
          }
          return const SizedBox.shrink();
        }),

        // Main content
        SignalBuilder(
            builder: (context) => ItemTableView(
                  items: controller.filteredItems.value,
                  allItems: controller.allItems.value,
                  hasSearchQuery: controller.searchQuery.value.isNotEmpty,
                  columns: columns,
                  sortKeys: sortKeys,
                  idOf: idOf,
                  tableNotifier: tableNotifier,
                )),
      ],
    );
  }
}
