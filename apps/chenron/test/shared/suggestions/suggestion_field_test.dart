import "dart:ui" show PointerDeviceKind;

import "package:chenron/shared/suggestions/suggestion_field.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  late TextEditingController controller;
  late List<String> selected;
  late List<String> submitted;

  setUp(() {
    controller = TextEditingController();
    selected = [];
    submitted = [];
  });
  tearDown(() => controller.dispose());

  Future<void> pumpField(
    WidgetTester tester, {
    List<String> options = const ["reflutter", "flutter", "dart", "flame"],
    SuggestionTokenFinder tokenFinder = wholeTextToken,
    bool highlightFirst = false,
    bool openOnEmptyToken = false,
    String completionSuffix = "",
    Alignment alignment = Alignment.topCenter,
  }) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Align(
          alignment: alignment,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SuggestionField<String>(
                controller: controller,
                options: [
                  for (final o in options) SuggestionOption(value: o, label: o),
                ],
                tokenFinder: tokenFinder,
                highlightFirst: highlightFirst,
                openOnEmptyToken: openOnEmptyToken,
                completionSuffix: completionSuffix,
                onSelected: selected.add,
                onSubmitted: submitted.add,
              ),
              const TextField(key: Key("next")),
            ],
          ),
        ),
      ),
    ));
    await tester.tap(find.byType(TextField).first);
    await tester.pump();
  }

  Future<void> type(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField).first, text);
    await tester.pump();
  }

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pump();
  }

  Future<void> pressEnter(WidgetTester tester) async {
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
  }

  List<String> shown(WidgetTester tester) => tester
      .widgetList<Text>(find.descendant(
        of: find.byType(ListView),
        matching: find.byType(Text),
      ))
      .map((t) => t.textSpan!.toPlainText())
      .toList();

  bool hasFocus(WidgetTester tester) => tester
      .widget<EditableText>(find.byType(EditableText).first)
      .focusNode
      .hasFocus;

  testWidgets("offers matches while typing, prefixes first", (tester) async {
    await pumpField(tester);
    expect(find.byType(ListView), findsNothing);

    await type(tester, "FL");
    expect(shown(tester), ["flutter", "flame", "reflutter"]);

    await type(tester, "zzz");
    expect(find.byType(ListView), findsNothing);
  });

  testWidgets("Enter submits what was typed, not the best match",
      (tester) async {
    await pumpField(tester);
    await type(tester, "flut");
    await pressEnter(tester);

    expect(submitted, ["flut"]);
    expect(selected, isEmpty);
    expect(hasFocus(tester), isTrue);
  });

  testWidgets("Enter takes the row chosen with the arrow keys",
      (tester) async {
    await pumpField(tester);
    await type(tester, "fl");
    await press(tester, LogicalKeyboardKey.arrowDown);
    await press(tester, LogicalKeyboardKey.arrowDown);
    await pressEnter(tester);

    expect(selected, ["flame"]);
    expect(submitted, isEmpty);
    expect(controller.text, "flame");
    expect(find.byType(ListView), findsNothing);
    expect(hasFocus(tester), isTrue);
  });

  testWidgets("the arrow keys wrap around", (tester) async {
    await pumpField(tester);
    await type(tester, "fl");
    await press(tester, LogicalKeyboardKey.arrowUp);
    await pressEnter(tester);

    expect(selected, ["reflutter"]);
  });

  testWidgets("typing on forgets the chosen row", (tester) async {
    await pumpField(tester);
    await type(tester, "fl");
    await press(tester, LogicalKeyboardKey.arrowDown);
    await type(tester, "flu");
    await pressEnter(tester);

    expect(submitted, ["flu"]);
  });

  testWidgets("Tab takes the best match, and moves on when there is none",
      (tester) async {
    await pumpField(tester);
    await type(tester, "flu");
    await press(tester, LogicalKeyboardKey.tab);
    expect(selected, ["flutter"]);
    expect(hasFocus(tester), isTrue);

    await press(tester, LogicalKeyboardKey.tab);
    expect(selected, hasLength(1));
    expect(hasFocus(tester), isFalse);
  });

  testWidgets("Esc closes the list until the text changes", (tester) async {
    await pumpField(tester);
    await type(tester, "fl");
    await press(tester, LogicalKeyboardKey.escape);
    expect(find.byType(ListView), findsNothing);

    await type(tester, "fla");
    expect(shown(tester), ["flame"]);
  });

  testWidgets("↓ opens the list in an empty field", (tester) async {
    await pumpField(tester);
    await press(tester, LogicalKeyboardKey.arrowDown);
    expect(shown(tester), hasLength(4));
    await pressEnter(tester);

    expect(selected, ["reflutter"]);
  });

  testWidgets("closes when the focus leaves", (tester) async {
    await pumpField(tester);
    await type(tester, "fl");
    await tester.tap(find.byKey(const Key("next")), warnIfMissed: false);
    tester
        .widget<EditableText>(find.byType(EditableText).first)
        .focusNode
        .unfocus();
    await tester.pump();

    expect(find.byType(ListView), findsNothing);
  });

  testWidgets("clicking a row takes it and keeps the focus", (tester) async {
    await pumpField(tester);
    await type(tester, "fl");
    await tester.tap(
      find.descendant(
        of: find.byType(ListView),
        matching: find.byType(InkWell).at(1),
      ),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pump();

    expect(selected, ["flame"]);
    expect(hasFocus(tester), isTrue);
  });

  testWidgets("highlightFirst makes Enter take the best match",
      (tester) async {
    await pumpField(tester, highlightFirst: true);
    await type(tester, "da");
    await pressEnter(tester);

    expect(selected, ["dart"]);
  });

  testWidgets("completes only the comma-separated part at the caret",
      (tester) async {
    await pumpField(tester, tokenFinder: commaSeparatedToken);
    await type(tester, "web, fla");
    expect(shown(tester), ["flame"]);
    await press(tester, LogicalKeyboardKey.tab);
    expect(controller.text, "web, flame");

    controller.value = const TextEditingValue(
      text: "dar, web",
      selection: TextSelection.collapsed(offset: 3),
    );
    await tester.pump();
    expect(shown(tester), ["dart"]);
    await press(tester, LogicalKeyboardKey.tab);
    expect(controller.text, "dart, web");
  });

  testWidgets("picks up options that arrive while typing", (tester) async {
    await pumpField(tester, options: const []);
    await type(tester, "fl");
    expect(find.byType(ListView), findsNothing);

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Align(
          alignment: Alignment.topCenter,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SuggestionField<String>(
                controller: controller,
                options: const [
                  SuggestionOption(value: "flame", label: "flame"),
                ],
                onSelected: selected.add,
                onSubmitted: submitted.add,
              ),
              const TextField(key: Key("next")),
            ],
          ),
        ),
      ),
    ));
    await tester.pump();
    expect(shown(tester), ["flame"]);
  });

  testWidgets("opens upwards when there is no room below", (tester) async {
    await pumpField(tester, alignment: Alignment.bottomCenter);
    await type(tester, "fl");

    expect(
      tester.getRect(find.byType(ListView)).bottom,
      lessThan(tester.getRect(find.byType(TextField).first).top),
    );
  });

  testWidgets("leaves the keys to an input method that is composing",
      (tester) async {
    await pumpField(tester);
    controller.value = const TextEditingValue(
      text: "fl",
      selection: TextSelection.collapsed(offset: 2),
      composing: TextRange(start: 0, end: 2),
    );
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();

    expect(selected, isEmpty);
  });
}
