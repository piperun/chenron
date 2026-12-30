import "package:chenron/shared/shortcuts/app_shortcuts.dart";
import "package:flutter/foundation.dart";
import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:trina_grid/trina_grid.dart";
import "package:vibe/vibe.dart";

/// Asks for the new keys of [shortcut]. Null if the user cancels.
Future<SingleActivator?> showRecordShortcutDialog(
  BuildContext context, {
  required AppShortcut shortcut,
}) =>
    showDialog<SingleActivator>(
      context: context,
      builder: (_) => _RecordShortcutDialog(shortcut: shortcut),
    );

class _RecordShortcutDialog extends StatefulWidget {
  final AppShortcut shortcut;

  const _RecordShortcutDialog({required this.shortcut});

  @override
  State<_RecordShortcutDialog> createState() => _RecordShortcutDialogState();
}

class _RecordShortcutDialogState extends State<_RecordShortcutDialog> {
  static final _ignoredKeys = {
    LogicalKeyboardKey.control,
    LogicalKeyboardKey.shift,
    LogicalKeyboardKey.alt,
    LogicalKeyboardKey.meta,
    LogicalKeyboardKey.altGraph,
    LogicalKeyboardKey.capsLock,
    LogicalKeyboardKey.numLock,
    LogicalKeyboardKey.scrollLock,
    LogicalKeyboardKey.fn,
  };

  /// With Cmd they hide, minimize, quit or close.
  static final _appleSystemKeys = {
    LogicalKeyboardKey.keyH,
    LogicalKeyboardKey.keyM,
    LogicalKeyboardKey.keyQ,
    LogicalKeyboardKey.keyW,
  };

  String? _problem;

  KeyEventResult _handleKey(FocusNode _, KeyEvent event) {
    final key = event.logicalKey;
    // Wait for the key that comes after Ctrl, and don't take the one that
    // opened this dialog.
    if (event is! KeyDownEvent ||
        _ignoredKeys.containsAll(LogicalKeyboardKey.collapseSynonyms({key}))) {
      return KeyEventResult.handled;
    }

    final keyboard = HardwareKeyboard.instance;
    final keys = SingleActivator(
      key,
      control: keyboard.isControlPressed,
      alt: keyboard.isAltPressed,
      shift: keyboard.isShiftPressed,
      meta: keyboard.isMetaPressed,
      includeRepeats: false,
    );
    // Closes the dialog.
    if (keys.isSameAs(const SingleActivator(LogicalKeyboardKey.escape))) {
      return KeyEventResult.ignored;
    }

    final problem = _problemWith(keys, event);
    if (problem == null) {
      Navigator.pop(context, keys);
    } else {
      setState(() => _problem = problem);
    }
    return KeyEventResult.handled;
  }

  String? _problemWith(SingleActivator keys, KeyEvent event) {
    if (keys.trigger.keyLabel.isEmpty) return "This key can't be used.";
    if (_isReservedBySystem(keys)) {
      return "${keys.label} belongs to the system.";
    }

    // The shortcuts come before the text fields and the tables, so they would
    // take these keys away from them.
    if (_isUsedByFlutter(event)) {
      return "${keys.label} is needed for typing and moving around.";
    }
    if (TrinaGridShortcut.defaultActions.keys
        .any((other) => other.accepts(event, HardwareKeyboard.instance))) {
      return "${keys.label} is needed in tables.";
    }
    if (_typesSomething(keys)) {
      return isApplePlatform
          ? "${keys.label} types something. Add ⌘ or ⌃."
          : "${keys.label} can type something. Use Ctrl or Alt with it, but "
              "not both.";
    }

    for (final other in AppShortcut.values) {
      if (other != widget.shortcut && other.keys.isSameAs(keys)) {
        return "${keys.label} is already used for “${other.label}”.";
      }
    }
    return null;
  }

  bool _isReservedBySystem(SingleActivator keys) {
    if (!isApplePlatform) {
      return keys.meta || keys.alt && keys.trigger == LogicalKeyboardKey.f4;
    }
    return keys.meta && _appleSystemKeys.contains(keys.trigger);
  }

  bool _isUsedByFlutter(KeyEvent event) {
    var isUsed = false;
    context.visitAncestorElements((element) {
      if (element.widget case Shortcuts(:final shortcuts)) {
        isUsed = shortcuts.keys
            .any((other) => other.accepts(event, HardwareKeyboard.instance));
      }
      return !isUsed;
    });
    return isUsed;
  }

  bool _typesSomething(SingleActivator keys) {
    final isFunctionKey = keys.trigger.keyId >= LogicalKeyboardKey.f1.keyId &&
        keys.trigger.keyId <= LogicalKeyboardKey.f24.keyId;
    if (isFunctionKey) return false;
    if (isApplePlatform) return !keys.control && !keys.meta;
    // Windows reports AltGr, which types characters like @, as Ctrl+Alt.
    if (keys.control && keys.alt) {
      return defaultTargetPlatform == TargetPlatform.windows;
    }
    return !keys.control && !keys.alt;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final problem = _problem;

    return Focus(
      autofocus: true,
      onKeyEvent: _handleKey,
      child: AlertDialog(
        title: Text("Keys for “${widget.shortcut.label}”"),
        content: SizedBox(
          width: 360,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text("Press the new keys to replace "
                  "${widget.shortcut.keys.label}, or Esc to cancel."),
              if (problem != null) ...[
                const SizedBox(height: 12),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    problem,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          MinorButton(
            label: "Cancel",
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
    );
  }
}
