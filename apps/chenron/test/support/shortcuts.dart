import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";

/// Presses [key] with [modifier] and returns whether the app used it.
Future<bool> pressShortcut(
  WidgetTester tester,
  LogicalKeyboardKey key, {
  LogicalKeyboardKey modifier = LogicalKeyboardKey.controlLeft,
}) async {
  await tester.sendKeyDownEvent(modifier);
  final handled = await tester.sendKeyEvent(key);
  await tester.sendKeyUpEvent(modifier);
  return handled;
}
