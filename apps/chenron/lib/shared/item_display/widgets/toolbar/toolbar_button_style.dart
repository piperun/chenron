import "package:chenron/shared/theme/theme_corners.dart";
import "package:material_ui/material_ui.dart";

/// The look of the outlined buttons in toolbars.
///
/// A theme that colours its outlined buttons keeps its own text colour, as
/// only the theme knows what is readable on its button. [highlight] marks a
/// button that is switched on.
ButtonStyle toolbarButtonStyle(BuildContext context, {Color? highlight}) {
  final theme = Theme.of(context);
  final themeSetsColor =
      theme.outlinedButtonTheme.style?.foregroundColor != null;

  return OutlinedButton.styleFrom(
    foregroundColor:
        themeSetsColor ? null : highlight ?? theme.colorScheme.onSurfaceVariant,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    shape: RoundedRectangleBorder(borderRadius: context.buttonRadius),
    side: BorderSide(color: highlight ?? theme.dividerColor),
  );
}
