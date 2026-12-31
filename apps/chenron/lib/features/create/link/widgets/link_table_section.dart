import "package:material_ui/material_ui.dart";
import "package:signals/signals_flutter.dart";
import "package:chenron/features/create/link/models/link_entry.dart";
import "package:chenron/notifiers/item_table_notifier.dart";
import "package:chenron/components/tables/item_table.dart";
import "package:chenron/features/create/link/renderers/link_column_builder.dart";
import "package:chenron/features/create/link/renderers/link_empty_state.dart";
import "package:chenron/features/create/link/renderers/link_table_actions.dart";

class LinkTableSection extends StatelessWidget {
  final List<LinkEntry> entries;
  final ItemTableNotifier notifier;
  final ValueChanged<Key> onEdit;
  final ValueChanged<Key> onDelete;
  final VoidCallback onDeleteSelected;
  final VoidCallback onClearAll;
  final Map<String, String> folderNames;
  final Set<String> globalTags;

  const LinkTableSection({
    super.key,
    required this.entries,
    required this.notifier,
    required this.onEdit,
    required this.onDelete,
    required this.onDeleteSelected,
    required this.onClearAll,
    required this.folderNames,
    this.globalTags = const {},
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SignalBuilder(builder: (context) {
      final checked = notifier.checked.value;
      return Card(
        margin: const EdgeInsets.only(bottom: 16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    "Prepared Links (${entries.length})",
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  LinkTableActions(
                    hasSelectedRows:
                        entries.any((entry) => checked.contains(entry.key)),
                    hasEntries: entries.isNotEmpty,
                    onDeleteSelected: onDeleteSelected,
                    onClearAll: onClearAll,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: entries.isEmpty
                    ? LinkEmptyState.build()
                    : ItemTable<LinkEntry>(
                        label: "Prepared links",
                        items: entries,
                        idOf: (entry) => entry.key,
                        columns: LinkColumnBuilder.build(
                          folderNames: folderNames,
                          globalTags: globalTags,
                          onEdit: onEdit,
                          onDelete: onDelete,
                        ),
                        sortKeys: LinkColumnBuilder.sortKeys,
                        notifier: notifier,
                      ),
              ),
            ],
          ),
        ),
      );
    });
  }
}
