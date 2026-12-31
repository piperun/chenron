import "package:chenron/features/settings/ui/shared/switch_row.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  Future<List<bool>> pumpRow(WidgetTester tester, {bool enabled = true}) async {
    final changes = <bool>[];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SwitchRow(
          label: "Dark mode",
          detail: "Easier on the eyes",
          value: false,
          onChanged: enabled ? changes.add : null,
        ),
      ),
    ));
    return changes;
  }

  testWidgets("a click on the text or on the switch changes it once",
      (tester) async {
    final changes = await pumpRow(tester);
    await tester.tap(find.text("Dark mode"));
    await tester.tap(find.text("Easier on the eyes"));
    await tester.tap(find.byType(Switch));
    expect(changes, [true, true, true]);
  });

  testWidgets("does nothing while it can't be changed", (tester) async {
    final changes = await pumpRow(tester, enabled: false);
    await tester.tap(find.text("Dark mode"));
    await tester.tap(find.byType(Switch));
    expect(changes, isEmpty);
  });

  testWidgets("is one stop for the keyboard", (tester) async {
    final changes = await pumpRow(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    final focused = FocusManager.instance.primaryFocus;
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(changes, [true]);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(FocusManager.instance.primaryFocus, focused);
  });

  testWidgets("is one named switch for screen readers", (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpRow(tester);
    expect(
      tester.getSemantics(find.byType(SwitchRow)),
      matchesSemantics(
        label: "Dark mode\nEasier on the eyes",
        hasToggledState: true,
        hasEnabledState: true,
        isEnabled: true,
        isFocusable: true,
        hasTapAction: true,
        hasFocusAction: true,
      ),
    );
    semantics.dispose();
  });
}
