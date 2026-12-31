import "package:chenron/shared/theme/theme_corners.dart";
import "package:material_ui/material_ui.dart";

/// The look of the tooltips in all charts.
///
/// A chart's colors are only sure to stand out from the card it is on, and
/// only as shapes. So the tooltip looks like the card, its text is in the
/// text color, and a dot in the color of the series goes before it.
class ChartTooltipStyle {
  static const padding = EdgeInsets.symmetric(horizontal: 12, vertical: 8);

  final Color background;
  final BorderSide border;
  final BorderRadius borderRadius;
  final TextStyle title;
  final TextStyle _value;

  ChartTooltipStyle.of(BuildContext context)
      : this._(Theme.of(context), context.buttonRadius);

  ChartTooltipStyle._(ThemeData theme, this.borderRadius)
      : background =
            theme.cardTheme.color ?? theme.colorScheme.surfaceContainerLow,
        border = BorderSide(color: theme.colorScheme.outline),
        title = TextStyle(
          color: theme.colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w600,
          fontSize: 11,
        ),
        _value = TextStyle(
          color: theme.colorScheme.onSurface,
          fontWeight: FontWeight.w600,
          fontSize: 12,
        );

  /// [text] after a dot in the [color] of its series.
  TextSpan entry(String text, {required Color? color}) {
    const dot = Icons.circle;
    return TextSpan(
      style: _value,
      children: [
        TextSpan(
          text: String.fromCharCode(dot.codePoint),
          style: TextStyle(
            color: color,
            fontFamily: dot.fontFamily,
            fontSize: 9,
          ),
        ),
        TextSpan(text: "  $text"),
      ],
    );
  }
}
