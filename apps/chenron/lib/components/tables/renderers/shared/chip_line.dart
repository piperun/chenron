import "package:material_ui/material_ui.dart";

/// Chips next to each other, cut off where the cell ends. The rows of a table
/// have one height, so they can't go on in a second line; a tooltip names all.
class ChipLine extends StatelessWidget {
  final List<String> labels;
  final Widget Function(String label) chipBuilder;

  const ChipLine({
    super.key,
    required this.labels,
    required this.chipBuilder,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: labels.join(", "),
      waitDuration: const Duration(milliseconds: 600),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const NeverScrollableScrollPhysics(),
        child: Row(
          spacing: 4,
          children: labels.map(chipBuilder).toList(),
        ),
      ),
    );
  }
}
