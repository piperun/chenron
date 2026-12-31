import "package:material_ui/material_ui.dart";
import "package:vibe/vibe.dart";

/// How round things are in the active theme.
///
/// The numbers live in the theme's [ShapeTokens], so a theme with square
/// corners is square everywhere.
extension ThemeCorners on BuildContext {
  /// Cards and other panels that lie on the page.
  BorderRadius get cardRadius =>
      BorderRadius.circular(ShapeTokens.of(this).cardCorner);

  /// Buttons and other small surfaces: toggles, tags, counts, tooltips.
  BorderRadius get buttonRadius =>
      BorderRadius.circular(ShapeTokens.of(this).buttonCorner);

  /// Text fields and small marks, such as color swatches.
  BorderRadius get inputRadius =>
      BorderRadius.circular(ShapeTokens.of(this).inputCorner);

  /// Dialogs and sheets that float above the page.
  BorderRadius get dialogRadius =>
      BorderRadius.circular(ShapeTokens.of(this).dialogCorner);

  /// The top of a chart's bars.
  BorderRadius get barRadius => BorderRadius.vertical(
        top: Radius.circular(ShapeTokens.of(this).inputCorner),
      );

  /// The top of a dialog, or of a sheet that rises from the bottom edge.
  BorderRadius get dialogTopRadius => BorderRadius.vertical(
        top: Radius.circular(ShapeTokens.of(this).dialogCorner),
      );
}
