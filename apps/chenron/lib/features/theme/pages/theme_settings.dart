import "package:chenron/features/settings/ui/shared/settings_section.dart";
import "package:chenron/features/theme/ui/components/available_theme_selector.dart";
import "package:chenron/features/theme/ui/components/dark_mode_switch.dart";
import "package:chenron/features/theme/ui/components/theme_options_section.dart";
import "package:material_ui/material_ui.dart";

class ThemeSettingsPanel extends StatelessWidget {
  const ThemeSettingsPanel({super.key});

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        SettingsSection(
          title: "Look",
          children: [DarkModeSwitch(), AvailableThemeSelector()],
        ),
        ThemeOptionsSection(),
      ],
    );
  }
}
