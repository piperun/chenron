import "dart:async";

import "package:chenron/features/settings/ui/shared/settings_section_header.dart";
import "package:chenron/features/settings/ui/shortcuts/record_shortcut_dialog.dart";
import "package:chenron/shared/shortcuts/app_shortcuts.dart";
import "package:chenron/shared/shortcuts/shortcut_store.dart";
import "package:chenron/utils/safe_async.dart";
import "package:material_ui/material_ui.dart";
import "package:signals/signals_flutter.dart";
import "package:vibe/vibe.dart";

class ShortcutSettings extends StatefulWidget {
  const ShortcutSettings({super.key});

  @override
  State<ShortcutSettings> createState() => _ShortcutSettingsState();
}

class _ShortcutSettingsState extends State<ShortcutSettings> {
  static const _store = ShortcutStore();

  Future<void> _run(String operation, Future<void> Function() action) =>
      safeAwait<void>(
        tag: "ShortcutSettings",
        operation: operation,
        action: action,
      );

  Future<void> _change(AppShortcut shortcut) async {
    final keys = await showRecordShortcutDialog(context, shortcut: shortcut);
    if (keys == null || !mounted) return;
    await _run("change the shortcut", () => _store.change(shortcut, keys));
  }

  Future<void> _reset(AppShortcut shortcut) async {
    for (final other in AppShortcut.values) {
      if (other != shortcut && other.keys.isSameAs(shortcut.defaultKeys)) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text("${other.keys.label} is now used for "
              "“${other.label}”. Change that first."),
        ));
        return;
      }
    }
    await _run("reset the shortcut", () => _store.reset(shortcut));
  }

  @override
  Widget build(BuildContext context) {
    return SignalBuilder(builder: (context) {
      final changed = chosenShortcutKeys.value.keys;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          const SettingsSectionHeader(
            title: "Keyboard shortcuts",
            description:
                "Click the keys to change them. That applies right away.",
          ),
          for (final shortcut in AppShortcut.values)
            _ShortcutTile(
              shortcut: shortcut,
              keysLabel: shortcut.keys.label,
              onChange: () => unawaited(_change(shortcut)),
              onReset: changed.contains(shortcut)
                  ? () => unawaited(_reset(shortcut))
                  : null,
            ),
          if (changed.isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: MinorButton(
                label: "Reset all",
                onPressed: () =>
                    unawaited(_run("reset the shortcuts", _store.resetAll)),
              ),
            ),
        ],
      );
    });
  }
}

class _ShortcutTile extends StatelessWidget {
  final AppShortcut shortcut;
  final String keysLabel;
  final VoidCallback onChange;

  /// Null if the keys are the default ones.
  final VoidCallback? onReset;

  const _ShortcutTile({
    required this.shortcut,
    required this.keysLabel,
    required this.onChange,
    required this.onReset,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Text(shortcut.label),
      subtitle: Text(switch (shortcut) {
        AppShortcut.newLink => "In an open folder, into that folder",
        AppShortcut.search => "On the main page and in an open folder",
        AppShortcut.save => "Links, folders and settings",
      }),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (onReset != null) ...[
            IconButton(
              key: Key("shortcut_reset_${shortcut.name}"),
              icon: const Icon(Icons.restart_alt),
              tooltip: "Reset to ${shortcut.defaultKeys.label}",
              onPressed: onReset,
            ),
            const SizedBox(width: 8),
          ],
          Tooltip(
            message: "Change the keys",
            child: MinorButton(
              key: Key("shortcut_keys_${shortcut.name}"),
              label: keysLabel,
              onPressed: onChange,
            ),
          ),
        ],
      ),
    );
  }
}
