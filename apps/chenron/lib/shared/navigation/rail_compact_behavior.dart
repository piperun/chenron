import "dart:ui" show VoidCallback;

import "package:forrest/forrest.dart";

/// Lets a tree in a navigation rail follow whether the page has collapsed
/// the rail.
final class RailCompactBehavior extends TreeCompactBehavior {
  RailCompactBehavior({
    required bool isCompact,
    required VoidCallback onToggle,
  })  : _isCompact = isCompact,
        _onToggle = onToggle;

  bool _isCompact;
  VoidCallback _onToggle;

  @override
  bool get isCompact => _isCompact;

  /// Takes over what the page asks for. Call it while the tree is rebuilt.
  void update({
    required bool isCompact,
    required VoidCallback onToggle,
  }) {
    _isCompact = isCompact;
    _onToggle = onToggle;
  }

  @override
  void toggle() => _onToggle();
}
