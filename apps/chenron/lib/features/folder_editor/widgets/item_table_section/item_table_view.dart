import "package:material_ui/material_ui.dart";
import "package:chenron/components/tables/item_table.dart";
import "package:database/models/item.dart";
import "package:chenron/notifiers/item_table_notifier.dart";
import "package:mood_ui/mood_ui.dart";
import "package:chenron/shared/empty_state/empty_state.dart";

class ItemTableView extends StatelessWidget {
  final List<FolderItem> items;
  final List<FolderItem> allItems;
  final bool hasSearchQuery;
  final List<MoodTableColumn<FolderItem>> columns;
  final Map<String, Comparable<Object?> Function(FolderItem item)> sortKeys;
  final Object Function(FolderItem item) idOf;
  final ItemTableNotifier tableNotifier;

  const ItemTableView({
    super.key,
    required this.items,
    required this.allItems,
    required this.hasSearchQuery,
    required this.columns,
    required this.sortKeys,
    required this.idOf,
    required this.tableNotifier,
  });

  @override
  Widget build(BuildContext context) {
    // No items at all
    if (items.isEmpty && allItems.isEmpty) {
      return const EmptyState(
        message: "No items in this folder",
        icon: Icons.folder_open,
      );
    }

    // Has items but search returned nothing
    if (items.isEmpty && hasSearchQuery) {
      return const EmptyState(
        message: "No items match your search",
        icon: Icons.search_off,
      );
    }

    // Show the table
    return SizedBox(
      height: 300,
      child: ItemTable<FolderItem>(
        label: "Folder items",
        items: items,
        idOf: idOf,
        columns: columns,
        sortKeys: sortKeys,
        notifier: tableNotifier,
      ),
    );
  }
}

