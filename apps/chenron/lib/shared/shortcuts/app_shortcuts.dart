import "package:flutter/foundation.dart";
import "package:flutter/services.dart";
import "package:flutter/widgets.dart";

/// The keyboard shortcuts of the app: Ctrl, or Cmd on Apple devices, and a
/// letter.
abstract final class AppShortcuts {
  static SingleActivator get newLink => _command(LogicalKeyboardKey.keyN);
  static SingleActivator get search => _command(LogicalKeyboardKey.keyK);
  static SingleActivator get save => _command(LogicalKeyboardKey.keyS);

  static bool get _isApple =>
      defaultTargetPlatform == TargetPlatform.macOS ||
      defaultTargetPlatform == TargetPlatform.iOS;

  static SingleActivator _command(LogicalKeyboardKey key) => SingleActivator(
        key,
        control: !_isApple,
        meta: _isApple,
        // Holding the keys must not save over and over.
        includeRepeats: false,
      );

  /// "Ctrl+S"
  static String label(SingleActivator shortcut) =>
      "${_isApple ? "⌘" : "Ctrl+"}${shortcut.trigger.keyLabel}";

  /// "Save (Ctrl+S)", for tooltips.
  static String hint(String action, SingleActivator shortcut) =>
      "$action (${label(shortcut)})";
}

/// Runs [bindings] while the page or dialog around it is on top, wherever the
/// focus is. A binding without an action is off.
///
/// Unlike [CallbackShortcuts] this needs no focus inside [child], which is lost
/// by a click next to a text field, and it comes before the cell editors and
/// column filters of the tables, which claim every key.
class RouteShortcuts extends StatefulWidget {
  final Map<ShortcutActivator, VoidCallback?> bindings;
  final Widget child;

  const RouteShortcuts({
    super.key,
    required this.bindings,
    required this.child,
  });

  @override
  State<RouteShortcuts> createState() => _RouteShortcutsState();
}

class _RouteShortcutsState extends State<RouteShortcuts> {
  ModalRoute<Object?>? _route;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addEarlyKeyEventHandler(_handleKey);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
  }

  @override
  void dispose() {
    FocusManager.instance.removeEarlyKeyEventHandler(_handleKey);
    super.dispose();
  }

  KeyEventResult _handleKey(KeyEvent event) {
    if (_route?.isCurrent == false) return KeyEventResult.ignored;
    for (final MapEntry(key: shortcut, value: action)
        in widget.bindings.entries) {
      if (action != null &&
          shortcut.accepts(event, HardwareKeyboard.instance)) {
        action();
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
