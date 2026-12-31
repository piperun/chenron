import "package:material_ui/material_ui.dart";
import "package:chenron/components/tables/renderers/shared/chip_line.dart";
import "package:chenron/shared/theme/theme_corners.dart";

/// Shared table cell that displays folder assignments.
///
/// Used by both link and document tables to render folders consistently.
class TableFoldersCell extends StatelessWidget {
  final List<String> folderIds;
  final Map<String, String> folderNames;
  final ThemeData theme;

  const TableFoldersCell({
    super.key,
    required this.folderIds,
    required this.folderNames,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    if (folderIds.isEmpty) {
      return const Text("default", style: TextStyle(fontSize: 12));
    }

    return ChipLine(
      labels: [for (final id in folderIds) folderNames[id] ?? id],
      chipBuilder: (folderName) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: theme.colorScheme.primaryContainer.withValues(alpha: 0.3),
            borderRadius: context.buttonRadius,
            border: Border.all(
              color: theme.colorScheme.primary.withValues(alpha: 0.3),
            ),
          ),
          child: Text(
            folderName,
            style: TextStyle(
              fontSize: 11,
              color: theme.colorScheme.onSurface,
            ),
          ),
        );
      },
    );
  }
}
