import "package:chenron/shared/shortcuts/app_shortcuts.dart";
import "package:flutter/services.dart";
import "package:flutter/widgets.dart";
import "package:shared_preferences/shared_preferences.dart";

/// Changes the keys of the shortcuts. That applies at once, and is remembered
/// for the next start.
class ShortcutStore {
  const ShortcutStore();

  Future<void> restore() async {
    final prefs = await SharedPreferences.getInstance();
    chosenShortcutKeys.value = {
      for (final shortcut in AppShortcut.values)
        if (_decode(prefs.getString(_prefsKey(shortcut))) case final keys?)
          shortcut: keys,
    };
  }

  Future<void> change(AppShortcut shortcut, SingleActivator keys) async {
    if (keys.isSameAs(shortcut.defaultKeys)) return reset(shortcut);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey(shortcut), _encode(keys));
    chosenShortcutKeys.value = {...chosenShortcutKeys.value, shortcut: keys};
  }

  Future<void> reset(AppShortcut shortcut) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefsKey(shortcut));
    chosenShortcutKeys.value = {...chosenShortcutKeys.value}..remove(shortcut);
  }

  Future<void> resetAll() async {
    for (final shortcut in AppShortcut.values) {
      await reset(shortcut);
    }
  }

  String _prefsKey(AppShortcut shortcut) => "shortcut_${shortcut.name}";

  /// "control+shift+115"
  String _encode(SingleActivator keys) => [
        if (keys.control) "control",
        if (keys.alt) "alt",
        if (keys.shift) "shift",
        if (keys.meta) "meta",
        keys.trigger.keyId,
      ].join("+");

  SingleActivator? _decode(String? text) {
    if (text == null) return null;
    final parts = text.split("+");
    final keyId = int.tryParse(parts.last);
    if (keyId == null) return null;
    return SingleActivator(
      LogicalKeyboardKey(keyId),
      control: parts.contains("control"),
      alt: parts.contains("alt"),
      shift: parts.contains("shift"),
      meta: parts.contains("meta"),
      includeRepeats: false,
    );
  }
}
