import "package:chenron/shared/shortcuts/app_shortcuts.dart";
import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";

import "../../support/shortcuts.dart";

void main() {
  late int saved;

  setUp(() => saved = 0);

  Future<void> pumpPage(WidgetTester tester, {bool canSave = true}) =>
      tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: RouteShortcuts(
            bindings: {AppShortcuts.save: canSave ? () => saved++ : null},
            child: Column(
              children: [
                const TextField(),
                // Like the cell editors of the tables.
                Focus(
                  onKeyEvent: (_, __) => KeyEventResult.handled,
                  child: Builder(
                    builder: (context) => TextButton(
                      onPressed: () => Focus.of(context).requestFocus(),
                      child: const Text("Cell"),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ));

  testWidgets("work wherever the focus is", (tester) async {
    await pumpPage(tester);
    await pressShortcut(tester, LogicalKeyboardKey.keyS);
    expect(saved, 1, reason: "nothing focused");

    await tester.tap(find.byType(TextField));
    await tester.pump();
    await pressShortcut(tester, LogicalKeyboardKey.keyS);
    expect(saved, 2, reason: "in a text field");

    await tester.tap(find.text("Cell"));
    await tester.pump();
    await pressShortcut(tester, LogicalKeyboardKey.keyS);
    expect(saved, 3, reason: "in something that claims every key");
  });

  testWidgets("don't reach a page below a dialog", (tester) async {
    await pumpPage(tester);
    final context = tester.element(find.byType(TextField));
    showDialog<void>(context: context, builder: (_) => const Dialog()).ignore();
    await tester.pumpAndSettle();
    await pressShortcut(tester, LogicalKeyboardKey.keyS);
    expect(saved, 0);

    Navigator.of(context).pop();
    await tester.pumpAndSettle();
    await pressShortcut(tester, LogicalKeyboardKey.keyS);
    expect(saved, 1);
  });

  testWidgets("run once while the keys are held", (tester) async {
    await pumpPage(tester);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyS);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.keyS);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyS);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);

    expect(saved, 1);
  });

  testWidgets("leave other keys and switched off actions alone",
      (tester) async {
    await pumpPage(tester);
    expect(await tester.sendKeyEvent(LogicalKeyboardKey.keyS), isFalse);
    await pumpPage(tester, canSave: false);
    expect(await pressShortcut(tester, LogicalKeyboardKey.keyS), isFalse);

    expect(saved, 0);
  });

  testWidgets("use the Command key on a Mac", (tester) async {
    await pumpPage(tester);
    await pressShortcut(tester, LogicalKeyboardKey.keyS);
    expect(saved, 0);
    await pressShortcut(tester, LogicalKeyboardKey.keyS,
        modifier: LogicalKeyboardKey.metaLeft);
    expect(saved, 1);
    expect(AppShortcuts.hint("Save", AppShortcuts.save), "Save (⌘S)");
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets("name the Ctrl key elsewhere", (tester) async {
    expect(AppShortcuts.hint("Save", AppShortcuts.save), "Save (Ctrl+S)");
  },
      variant: const TargetPlatformVariant(
          {TargetPlatform.linux, TargetPlatform.windows}));
}
