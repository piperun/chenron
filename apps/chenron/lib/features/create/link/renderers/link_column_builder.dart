import "package:material_ui/material_ui.dart";
import "package:mood_ui/mood_ui.dart";
import "package:chenron/features/create/link/models/link_entry.dart";
import "package:chenron/features/create/link/renderers/link_status_renderer.dart";
import "package:chenron/components/tables/renderers/shared/tags_renderer.dart";
import "package:chenron/components/tables/renderers/shared/folders_renderer.dart";
import "package:chenron/components/tables/renderers/shared/actions_renderer.dart";

/// Builder for creating link table columns
///
/// Composes shared renderers (tags, folders, actions) with link-specific
/// renderers (status, validation) to create the complete column definition.
class LinkColumnBuilder {
  /// What the sortable columns sort by.
  static final Map<String, Comparable<Object?> Function(LinkEntry entry)>
      sortKeys = {
    "url": (entry) => entry.url.toLowerCase(),
    "archived": (entry) => entry.isArchived ? 1 : 0,
  };

  static List<MoodTableColumn<LinkEntry>> build({
    required Map<String, String> folderNames,
    required Set<String> globalTags,
    required ValueChanged<Key> onEdit,
    required ValueChanged<Key> onDelete,
  }) {
    return [
      MoodTableColumn(
        id: "status",
        label: "Status",
        width: 72,
        labelsCells: false,
        cell: (context, entry) =>
            LinkStatusRenderer.build(entry, Theme.of(context), context),
      ),
      MoodTableColumn(
        id: "url",
        label: "URL",
        minWidth: 120,
        locked: true,
        sortable: true,
        cell: (_, entry) => Tooltip(
          message: entry.url,
          waitDuration: const Duration(milliseconds: 600),
          child: Text(entry.url),
        ),
      ),
      MoodTableColumn(
        id: "tags",
        label: "Tags",
        width: 200,
        dropOrder: 1,
        cell: (context, entry) => TableTagsCell(
          tags: {...entry.tags, ...globalTags}.toList(),
          theme: Theme.of(context),
        ),
      ),
      MoodTableColumn(
        id: "folders",
        label: "Folders",
        width: 180,
        dropOrder: 2,
        cell: (context, entry) => TableFoldersCell(
          folderIds: entry.folderIds,
          folderNames: folderNames,
          theme: Theme.of(context),
        ),
      ),
      MoodTableColumn(
        id: "archived",
        label: "Archive",
        width: 88,
        dropOrder: 3,
        sortable: true,
        cell: (_, entry) => Text(entry.isArchived ? "Yes" : "No"),
      ),
      MoodTableColumn(
        id: "actions",
        label: "Actions",
        width: 116,
        // What the buttons need.
        minWidth: 112,
        locked: true,
        labelsCells: false,
        cell: (context, entry) => TableActionsCell<LinkEntry>(
          item: entry,
          itemKey: entry.key,
          theme: Theme.of(context),
          onEdit: onEdit,
          onDelete: onDelete,
        ),
      ),
    ];
  }
}
