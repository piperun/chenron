import "package:chenron/features/statistics/widgets/chart_tooltip.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:vibe/vibe.dart";

void main() {
  /// How well [text] can be read on [ground], from 1 to 21.
  double contrast(Color text, Color ground) {
    final a = text.computeLuminance() + 0.05;
    final b = ground.computeLuminance() + 0.05;
    return a > b ? a / b : b / a;
  }

  final nier = NierTheme().build();
  for (final (name, theme) in [
    ("light", ThemeData.light()),
    ("dark", ThemeData.dark()),
    ("light Nier", nier.light),
    ("dark Nier", nier.dark),
  ]) {
    testWidgets("the text can be read in $name", (tester) async {
      late ChartTooltipStyle tooltip;
      await tester.pumpWidget(Theme(
        data: theme,
        child: Builder(builder: (context) {
          tooltip = ChartTooltipStyle.of(context);
          return const SizedBox();
        }),
      ));

      // The color of a series is only for its dot.
      final entry = tooltip.entry("Links: 3", color: tooltip.background);
      final [dot, text] = entry.children!.cast<TextSpan>();
      expect(dot.style!.color, tooltip.background);
      expect(text.text, contains("Links: 3"));
      expect(text.style?.color, isNull);
      expect(contrast(entry.style!.color!, tooltip.background),
          greaterThanOrEqualTo(4.5));
      expect(contrast(tooltip.title.color!, tooltip.background),
          greaterThanOrEqualTo(4.5));
    });
  }
}
