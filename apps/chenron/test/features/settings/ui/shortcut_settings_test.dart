import "package:chenron/features/settings/ui/shortcuts/shortcut_settings.dart";
import "package:chenron/shared/shortcuts/app_shortcuts.dart";
import "package:chenron/shared/shortcuts/shortcut_store.dart";
import "package:chenron_mockups/chenron_mockups.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:shared_preferences/shared_preferences.dart";

import "../../../support/shortcuts.dart";

const _control = LogicalKeyboardKey.controlLeft;
const _shift = LogicalKeyboardKey.shiftLeft;
const _alt = LogicalKeyboardKey.altLeft;
const _meta = LogicalKeyboardKey.metaLeft;

void main() {
  const store = ShortcutStore();

  setUpAll(installTestLogger);
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => chosenShortcutKeys.value = {});

  Finder keysOf(AppShortcut shortcut) =>
      find.byKey(Key("shortcut_keys_${shortcut.name}"));
  Finder resetOf(AppShortcut shortcut) =>
      find.byKey(Key("shortcut_reset_${shortcut.name}"));

  Future<void> pumpPage(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: ShortcutSettings()),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> press(WidgetTester tester, List<LogicalKeyboardKey> keys) async {
    for (final key in keys) {
      await tester.sendKeyDownEvent(key);
    }
    for (final key in keys.reversed) {
      await tester.sendKeyUpEvent(key);
    }
    await tester.pumpAndSettle();
  }

  Future<void> change(
    WidgetTester tester,
    AppShortcut shortcut,
    List<LogicalKeyboardKey> keys,
  ) async {
    await tester.tap(keysOf(shortcut));
    await tester.pumpAndSettle();
    await press(tester, keys);
  }

  testWidgets("new keys apply at once and after a restart", (tester) async {
    await pumpPage(tester);
    expect(resetOf(AppShortcut.save), findsNothing);
    await change(
        tester, AppShortcut.save, [_control, _shift, LogicalKeyboardKey.enter]);

    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text("Ctrl+Shift+Enter"), findsOneWidget);
    expect(AppShortcut.save.hint("Save"), "Save (Ctrl+Shift+Enter)");

    chosenShortcutKeys.value = {};
    await store.restore();
    expect(AppShortcut.save.keys.label, "Ctrl+Shift+Enter");
    expect(AppShortcut.save.keys.includeRepeats, isFalse);
    expect(AppShortcut.search.keys.label, "Ctrl+K");
  });

  testWidgets("Esc and Cancel change nothing", (tester) async {
    await pumpPage(tester);
    await change(tester, AppShortcut.save, [LogicalKeyboardKey.escape]);
    expect(find.byType(AlertDialog), findsNothing);

    await change(tester, AppShortcut.save, [_control]);
    expect(find.byType(AlertDialog), findsOneWidget,
        reason: "waits for a key after Ctrl");
    await tester.tap(find.text("Cancel"));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(chosenShortcutKeys.value, isEmpty);
  });

  testWidgets("opened with the keyboard, it doesn't take that key",
      (tester) async {
    await pumpPage(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    expect(find.text("Press the new keys to replace Ctrl+N, or Esc to cancel."),
        findsOneWidget);
    expect(find.textContaining("needed for"), findsNothing);
  });

  Future<void> expectRefused(
    WidgetTester tester,
    Map<List<LogicalKeyboardKey>, String> problems,
  ) async {
    await pumpPage(tester);
    await tester.tap(keysOf(AppShortcut.save));
    await tester.pumpAndSettle();
    for (final MapEntry(key: keys, value: problem) in problems.entries) {
      await press(tester, keys);
      expect(find.textContaining(problem), findsOneWidget,
          reason: keys.map((key) => key.keyLabel).join("+"));
    }
    expect(chosenShortcutKeys.value, isEmpty);
  }

  testWidgets("keys that are needed elsewhere are refused", (tester) async {
    await expectRefused(tester, {
      [LogicalKeyboardKey.keyJ]: "J can type something",
      [_shift, LogicalKeyboardKey.keyJ]: "Shift+J can type something",
      [_control, LogicalKeyboardKey.keyC]: "Ctrl+C is needed for typing",
      [_control, LogicalKeyboardKey.keyZ]: "Ctrl+Z is needed for typing",
      [_control, LogicalKeyboardKey.arrowLeft]: "is needed for typing",
      [LogicalKeyboardKey.tab]: "Tab is needed for typing",
      [LogicalKeyboardKey.enter]: "Enter is needed for typing",
      [LogicalKeyboardKey.pageDown]: "is needed for typing and moving",
      [LogicalKeyboardKey.home]: "is needed for typing and moving",
      [_alt, LogicalKeyboardKey.f4]: "Alt+F4 belongs to the system",
      [_meta, LogicalKeyboardKey.keyJ]: "belongs to the system",
      [_control, LogicalKeyboardKey.keyK]: "used for “Go to the search”",
    });
  },
      variant: const TargetPlatformVariant(
          {TargetPlatform.linux, TargetPlatform.windows}));

  testWidgets("keys that are needed elsewhere are refused on a Mac",
      (tester) async {
    await expectRefused(tester, {
      [_alt, LogicalKeyboardKey.keyJ]: "⌥J types something",
      [_meta, LogicalKeyboardKey.keyC]: "⌘C is needed for typing",
      [_meta, LogicalKeyboardKey.keyQ]: "⌘Q belongs to the system",
      [_meta, LogicalKeyboardKey.keyN]: "⌘N is already used",
    });
    await press(tester, [_shift, _meta, LogicalKeyboardKey.keyS]);
    expect(find.text("⇧⌘S"), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets("Ctrl+Alt is AltGr on Windows", (tester) async {
    await expectRefused(tester, {
      [_control, _alt, LogicalKeyboardKey.keyQ]: "Ctrl+Alt+Q can type",
    });
    await press(tester, [_control, _alt, LogicalKeyboardKey.f5]);
    expect(find.text("Ctrl+Alt+F5"), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets("Ctrl+Alt is allowed on Linux, and keys like F5 alone",
      (tester) async {
    await pumpPage(tester);
    await change(
        tester, AppShortcut.save, [_control, _alt, LogicalKeyboardKey.keyQ]);
    expect(find.text("Ctrl+Alt+Q"), findsOneWidget);
    await change(tester, AppShortcut.save, [LogicalKeyboardKey.f5]);
    expect(find.text("F5"), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

  testWidgets("default keys come back one by one or all together",
      (tester) async {
    await pumpPage(tester);
    await change(
        tester, AppShortcut.newLink, [_control, LogicalKeyboardKey.keyL]);
    await change(
        tester, AppShortcut.search, [_control, LogicalKeyboardKey.keyN]);
    expect(AppShortcut.search.keys.label, "Ctrl+N");

    // Ctrl+N is taken now.
    await tester.tap(resetOf(AppShortcut.newLink));
    await tester.pumpAndSettle();
    expect(
        find.textContaining("now used for “Go to the search”"), findsOneWidget);
    expect(AppShortcut.newLink.keys.label, "Ctrl+L");

    await tester.tap(resetOf(AppShortcut.search));
    await tester.pumpAndSettle();
    expect(chosenShortcutKeys.value.keys, [AppShortcut.newLink]);
    await tester.tap(find.text("Reset all"));
    await tester.pumpAndSettle();
    expect(chosenShortcutKeys.value, isEmpty);
    expect(find.text("Reset all"), findsNothing);
    await store.restore();
    expect(chosenShortcutKeys.value, isEmpty);
  });

  testWidgets("choosing the default keys is a reset", (tester) async {
    await pumpPage(tester);
    await change(tester, AppShortcut.save, [LogicalKeyboardKey.f5]);
    await change(tester, AppShortcut.save, [_control, LogicalKeyboardKey.keyS]);
    expect(resetOf(AppShortcut.save), findsNothing);
    expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
  });

  test("a stored shortcut that makes no sense is ignored", () async {
    SharedPreferences.setMockInitialValues({"shortcut_save": "control+oops"});
    await store.restore();
    expect(AppShortcut.save.keys.label, "Ctrl+S");
  });

  test("letters of other alphabets survive a restart", () async {
    await store.change(
      AppShortcut.save,
      const SingleActivator(LogicalKeyboardKey(0xe9), control: true),
    );
    chosenShortcutKeys.value = {};
    await store.restore();
    expect(AppShortcut.save.keys.label, "Ctrl+É");
  });

  testWidgets("a changed shortcut replaces the old one", (tester) async {
    var saved = 0;
    await tester.pumpWidget(MaterialApp(
      home: RouteShortcuts(
        bindings: {AppShortcut.save: () => saved++},
        child: const Scaffold(),
      ),
    ));
    await store.change(
      AppShortcut.save,
      const SingleActivator(LogicalKeyboardKey.keyD, control: true),
    );

    await pressShortcut(tester, LogicalKeyboardKey.keyS);
    expect(saved, 0);
    await pressShortcut(tester, LogicalKeyboardKey.keyD);
    expect(saved, 1);
  });
}
