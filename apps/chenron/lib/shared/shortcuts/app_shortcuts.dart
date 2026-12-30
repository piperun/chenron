import "package:flutter/foundation.dart";
import "package:flutter/services.dart";
import "package:flutter/widgets.dart";
import "package:signals/signals_flutter.dart";

/// The keys the user chose instead of the default ones. Change them with a
/// `ShortcutStore`, which also remembers them.
final Signal<Map<AppShortcut, SingleActivator>> chosenShortcutKeys = signal({});

/// What the keyboard can do wherever the focus is on a page. By default with
/// Ctrl, or Cmd on Apple devices, and a letter.
enum AppShortcut {
  newLink(LogicalKeyboardKey.keyN),
  search(LogicalKeyboardKey.keyK),
  save(LogicalKeyboardKey.keyS);

  final LogicalKeyboardKey _defaultKey;

  const AppShortcut(this._defaultKey);

  String get label => switch (this) {
        newLink => "Add a link",
        search => "Go to the search",
        save => "Save",
      };

  SingleActivator get defaultKeys => SingleActivator(
        _defaultKey,
        control: !isApplePlatform,
        meta: isApplePlatform,
        // Holding the keys must not save over and over.
        includeRepeats: false,
      );

  SingleActivator get keys => chosenShortcutKeys.value[this] ?? defaultKeys;

  /// "Save (Ctrl+S)", for tooltips.
  String hint(String action) => "$action (${keys.label})";
}

bool get isApplePlatform =>
    defaultTargetPlatform == TargetPlatform.macOS ||
    defaultTargetPlatform == TargetPlatform.iOS;

extension ShortcutKeys on SingleActivator {
  /// "Ctrl+Shift+S", or "⇧⌘S" on Apple devices.
  String get label {
    final key =
        trigger == LogicalKeyboardKey.space ? "Space" : trigger.keyLabel;
    if (isApplePlatform) {
      return [
        if (control) "⌃",
        if (alt) "⌥",
        if (shift) "⇧",
        if (meta) "⌘",
        key,
      ].join();
    }
    return [
      if (control) "Ctrl",
      if (alt) "Alt",
      if (shift) "Shift",
      if (meta) "Meta",
      key,
    ].join("+");
  }

  bool isSameAs(SingleActivator other) =>
      trigger == other.trigger &&
      control == other.control &&
      alt == other.alt &&
      shift == other.shift &&
      meta == other.meta;
}

/// Runs [bindings] while the page or dialog around it is on top, wherever the
/// focus is. A binding without an action is off.
///
/// Unlike [CallbackShortcuts] this needs no focus inside [child], which is lost
/// by a click next to a text field, and it comes before the cell editors and
/// column filters of the tables, which claim every key.
class RouteShortcuts extends StatefulWidget {
  final Map<AppShortcut, VoidCallback?> bindings;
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
          shortcut.keys.accepts(event, HardwareKeyboard.instance)) {
        action();
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
