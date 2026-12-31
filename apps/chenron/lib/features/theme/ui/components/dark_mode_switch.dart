import "dart:async";

import "package:material_ui/material_ui.dart";
import "package:signals/signals_flutter.dart";

import "package:chenron/features/settings/ui/shared/switch_row.dart";
import "package:chenron/features/theme/state/theme_manager.dart";
import "package:chenron/locator.dart";

/// Switch row bound to [ThemeManager.themeModeSignal]. Reads the
/// current brightness and writes through [ThemeManager.setDarkMode].
class DarkModeSwitch extends StatelessWidget {
  const DarkModeSwitch({super.key});

  @override
  Widget build(BuildContext context) {
    final ThemeManager manager = locator.get<ThemeManager>();

    return SignalBuilder(builder: (BuildContext context) {
      final ThemeMode? mode = manager.themeModeSignal.value;
      final bool isDark = mode == ThemeMode.dark;
      return SwitchRow(
        label: "Dark mode",
        value: isDark,
        onChanged: (bool newValue) {
          unawaited(manager.setDarkMode(isDark: newValue));
        },
      );
    });
  }
}
