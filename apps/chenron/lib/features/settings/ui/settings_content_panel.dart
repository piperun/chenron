import "package:chenron/features/browser_extension/ui/browser_extension_settings.dart";
import "package:chenron/features/settings/models/settings_category.dart";
import "package:chenron/features/settings/ui/archive/archive_settings.dart";
import "package:chenron/features/settings/ui/import_export/import_export_settings.dart";
import "package:chenron/features/settings/ui/display/display_settings.dart";
import "package:chenron/features/settings/ui/shortcuts/shortcut_settings.dart";
import "package:chenron/features/settings/ui/storage/backup_settings.dart";
import "package:chenron/features/settings/ui/storage/cache_settings_panel.dart";
import "package:chenron/features/settings/ui/storage/database_settings_panel.dart";
import "package:chenron/features/settings/ui/tags/tag_management_settings.dart";
import "package:chenron/features/theme/pages/theme_settings.dart";
import "package:chenron/shared/shortcuts/app_shortcuts.dart";
import "package:material_ui/material_ui.dart";
import "package:page_layout/page_layout.dart";
import "package:signals/signals_flutter.dart";
import "package:vibe/vibe.dart";

/// Keeps controls beside their labels for as long as both fit, also in narrow
/// windows: a switch on a line of its own only takes up space.
const _pageLayout = PageLayoutTheme(
  narrowWidth: 320,
  minLabelWidth: 160,
  minValueWidth: 320,
);

class SettingsContentPanel extends StatelessWidget {
  final SettingsCategory category;
  final VoidCallback onSave;
  final bool isSaving;
  final bool hasUnsavedChanges;

  const SettingsContentPanel({
    super.key,
    required this.category,
    required this.onSave,
    required this.isSaving,
    required this.hasUnsavedChanges,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final save = isSaving || !hasUnsavedChanges ? null : onSave;

    return RouteShortcuts(
      bindings: {AppShortcut.save: save},
      child: Theme(
        data: theme.copyWith(
          extensions: [...theme.extensions.values, _pageLayout],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PageColumn(
              padding: const EdgeInsets.only(top: 16),
              child: Text(
                category.label,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const Divider(),
            Expanded(
              // The whole width scrolls, not just the column.
              child: ListView(
                children: [
                  PageColumn(
                    child: _SettingsCategoryContent(category: category),
                  ),
                ],
              ),
            ),
            PageColumn(
              padding: const EdgeInsets.only(top: 16, bottom: 24),
              child: Center(
                heightFactor: 1,
                // The keys can change while this is on screen.
                child: SignalBuilder(
                  builder: (context) => Tooltip(
                    message: AppShortcut.save.hint("Save"),
                    child: MinorButton(
                      label: "Save Settings",
                      onPressed: save,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingsCategoryContent extends StatelessWidget {
  final SettingsCategory category;

  const _SettingsCategoryContent({required this.category});

  @override
  Widget build(BuildContext context) {
    return switch (category) {
      SettingsCategory.theme => const ThemeSettingsPanel(),
      SettingsCategory.display => const DisplaySettingsPanel(),
      SettingsCategory.database => const DatabaseSettingsPanel(),
      SettingsCategory.cache => const CacheSettingsPanel(),
      SettingsCategory.backup => const BackupSettings(),
      SettingsCategory.archive => const ArchiveSettingsPanel(),
      SettingsCategory.importExport => const ImportExportSettingsPanel(),
      SettingsCategory.browserExtension => const BrowserExtensionSettings(),
      SettingsCategory.shortcuts => const ShortcutSettings(),
      SettingsCategory.tags => const TagManagementSettings(),
      // Parent categories: show first child's content as fallback
      SettingsCategory.appearance => const ThemeSettingsPanel(),
      SettingsCategory.storage => const DatabaseSettingsPanel(),
    };
  }
}
