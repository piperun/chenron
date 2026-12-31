import "package:material_ui/material_ui.dart";
import "package:chenron/components/tables/renderers/shared/chip_line.dart";
import "package:chenron/shared/theme/theme_corners.dart";

/// Shared table cell that displays a list of tags.
///
/// Used by both link and document tables to render tags consistently.
class TableTagsCell extends StatelessWidget {
  final List<String> tags;
  final ThemeData theme;

  const TableTagsCell({
    super.key,
    required this.tags,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    if (tags.isEmpty) {
      return Text("-",
          style: TextStyle(color: theme.colorScheme.onSurfaceVariant));
    }

    return ChipLine(
      labels: tags,
      chipBuilder: (tag) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: theme.colorScheme.secondaryContainer,
            borderRadius: context.buttonRadius,
          ),
          child: Text(
            "#$tag",
            style: TextStyle(
              fontSize: 12,
              color: theme.colorScheme.onSecondaryContainer,
            ),
          ),
        );
      },
    );
  }
}
