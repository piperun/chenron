import "package:material_ui/material_ui.dart";
import "package:page_layout/page_layout.dart";
import "package:vibe/vibe.dart";

/// A titled group of rows on a settings page.
class SettingsSection extends StatelessWidget {
  final String title;
  final String? description;
  final List<Widget> children;

  const SettingsSection({
    super.key,
    required this.title,
    this.description,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final typography = TypographyTokens.of(context);
    final description = this.description;

    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          // BlockHeading takes its text style from the theme.
          Theme(
            data: theme.copyWith(
              textTheme: theme.textTheme.copyWith(
                titleMedium: theme.textTheme.titleMedium?.copyWith(
                  letterSpacing: typography.headerLetterSpacing,
                ),
              ),
            ),
            child: BlockHeading(
              title: typography.formatHeader(title),
              level: HeadingLevel.section,
            ),
          ),
          if (description != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                description,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ...children,
        ],
      ),
    );
  }
}
