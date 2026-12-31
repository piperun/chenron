import "package:chenron/components/search_field.dart";
import "package:chenron/shared/search/search_controller.dart";
import "package:chenron/shared/search/searchbar.dart";
import "package:chenron_mockups/chenron_mockups.dart";
import "package:database/database.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:get_it/get_it.dart";
import "package:shared_preferences/shared_preferences.dart";
import "package:signals/signals.dart";

class _MockAppDatabaseLifecycle extends AppDatabaseLifecycle {
  final AppDatabase _injected;

  _MockAppDatabaseLifecycle(this._injected);

  @override
  AppDatabase get database => _injected;

  @override
  AppDatabase get appDatabase => _injected;

  @override
  AppDatabase buildDatabase({
    required String databaseName,
    required String customPath,
    required bool setupOnInit,
  }) =>
      throw UnimplementedError("Mock does not build databases");
}

void main() {
  late MockDatabaseHelper mockDb;
  late SearchBarController controller;

  setUpAll(installTestLogger);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    mockDb = MockDatabaseHelper();
    await mockDb.setup();
    controller = SearchBarController();
    await GetIt.I.reset();
    GetIt.I.registerSingleton<Signal<AppDatabaseLifecycle>>(
      signal<AppDatabaseLifecycle>(_MockAppDatabaseLifecycle(mockDb.database)),
    );
  });

  tearDown(() async {
    controller.dispose();
    await mockDb.dispose();
    await GetIt.I.reset();
  });

  Future<void> pumpBar(WidgetTester tester) => tester.pumpWidget(MaterialApp(
        home: Scaffold(body: GlobalSearchBar(externalController: controller)),
      ));

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets("submits to a handler registered after the bar was built",
      (tester) async {
    await pumpBar(tester);
    final submitted = <String>[];
    controller.onSubmitted = submitted.add;

    await tester.enterText(find.byType(SearchField), "#dart");
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester);

    expect(submitted, ["#dart"]);
  });

  testWidgets("setting the query leaves the caret behind it", (tester) async {
    controller.value = "#dart ";

    expect(controller.textController.selection,
        const TextSelection.collapsed(offset: 6));
  });

  testWidgets("keys used by the suggestions don't act on the text as well",
      (tester) async {
    for (var i = 0; i < 12; i++) {
      await mockDb.createTestFolder(title: "Search me $i");
    }
    await pumpBar(tester);
    await tester.enterText(find.byType(SearchField), "Search");
    await settle(tester);
    ListTile selected() => tester
        .widgetList<ListTile>(find.byType(ListTile))
        .singleWhere((tile) => tile.selected);

    // Far enough to leave the visible part of the list.
    final rows = find.byType(ListTile);
    expect(rows, findsWidgets);
    expect(await tester.sendKeyEvent(LogicalKeyboardKey.enter), isFalse);
    for (var i = 0; i < 8; i++) {
      // Whether a key is handled decides if the platform also acts on it.
      expect(await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown), isTrue);
      await tester.pump();
      await tester.pump();
    }
    final list = tester.getRect(find.byType(ListView));
    final tile = tester.getRect(find.byWidget(selected()));
    expect(tile.bottom, lessThanOrEqualTo(list.bottom));
    expect(tile.top, greaterThanOrEqualTo(list.top));

    expect(await tester.sendKeyEvent(LogicalKeyboardKey.escape), isTrue);
    await tester.pump();
    expect(find.byType(ListView), findsNothing);
    expect(await tester.sendKeyEvent(LogicalKeyboardKey.enter), isFalse);
  });

  testWidgets("the button in the field submits too, the other one empties it",
      (tester) async {
    await pumpBar(tester);
    final submitted = <String>[];
    controller.onSubmitted = submitted.add;
    await tester.enterText(find.byType(SearchField), "dart");
    await settle(tester);

    await tester.tap(find.byIcon(Icons.arrow_forward));
    await settle(tester);
    expect(submitted, ["dart"]);

    await tester.tap(find.bySemanticsLabel(RegExp("^Clear")));
    await settle(tester);
    expect(controller.query.value, isEmpty);
    expect(submitted, ["dart"]);
  });

  testWidgets("marks what was searched for in the suggestions", (tester) async {
    await mockDb.createTestFolder(title: "Weekend recipes");
    await pumpBar(tester);
    await tester.enterText(find.byType(SearchField), "RECI");
    await settle(tester);

    final parts = <String, FontWeight?>{};
    tester
        .widget<RichText>(find.descendant(
          of: find.byType(ListTile),
          matching: find.text("Weekend recipes", findRichText: true),
        ))
        .text
        .visitChildren((span) {
      if (span is TextSpan && span.text != null) {
        parts[span.text!] = span.style?.fontWeight;
      }
      return true;
    });
    expect(parts, {
      "Weekend ": null,
      "reci": FontWeight.bold,
      "pes": null,
    });
  });

  testWidgets("a selected suggestion is in the color for its background",
      (tester) async {
    await mockDb.createTestFolder(title: "Weekend recipes");
    await pumpBar(tester);
    await tester.enterText(find.byType(SearchField), "Week");
    await settle(tester);
    final title = find.descendant(
      of: find.byType(ListTile),
      matching: find.text("Weekend recipes", findRichText: true),
    );
    final colors = Theme.of(tester.element(title)).colorScheme;
    Color? color() => tester.widget<RichText>(title).text.style?.color;
    expect(color(), colors.onSurface);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await settle(tester);

    expect(tester.widget<ListTile>(find.byType(ListTile)).selected, isTrue);
    expect(color(), colors.onPrimaryContainer);
  });
}
