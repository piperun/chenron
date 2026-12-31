import "package:chenron/components/tables/item_table.dart";
import "package:chenron/notifiers/item_table_notifier.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:mood_ui/mood_ui.dart";

void main() {
  late ItemTableNotifier notifier;

  setUp(() => notifier = ItemTableNotifier());
  tearDown(() => notifier.dispose());

  Future<void> pumpTable(WidgetTester tester, List<String> items) =>
      tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: ItemTable<String>(
            label: "Fruits",
            items: items,
            idOf: (item) => item,
            columns: [
              MoodTableColumn(
                id: "name",
                label: "Name",
                locked: true,
                sortable: true,
                cell: (_, item) => Text(item),
              ),
            ],
            sortKeys: {"name": (item) => item},
            notifier: notifier,
          ),
        ),
      ));

  List<String> shownItems(
          WidgetTester tester, List<String> items) =>
      items.toList()
        ..sort((a, b) => tester
            .getTopLeft(find.text(a))
            .dy
            .compareTo(tester.getTopLeft(find.text(b)).dy));

  const items = ["pear", "apple", "fig", "plum"];

  testWidgets("sorts by a heading and back to front again", (tester) async {
    await pumpTable(tester, items);
    expect(shownItems(tester, items), items);

    await tester.tap(find.text("Name"));
    await tester.pumpAndSettle();
    expect(shownItems(tester, items), ["apple", "fig", "pear", "plum"]);

    await tester.tap(find.text("Name"));
    await tester.pumpAndSettle();
    expect(shownItems(tester, items), ["plum", "pear", "fig", "apple"]);
  });

  testWidgets("a row is checked by its checkbox, a click or Space",
      (tester) async {
    await pumpTable(tester, items);

    // The first one checks all rows.
    await tester.tap(find.byType(Checkbox).at(1));
    await tester.pumpAndSettle();
    expect(notifier.checked.value, {"pear"});

    await tester.tap(find.text("fig"));
    await tester.pumpAndSettle();
    expect(notifier.checked.value, {"pear", "fig"});

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(notifier.checked.value, {"pear", "fig", "plum"});
  });

  testWidgets("Shift checks everything in between, as shown", (tester) async {
    await pumpTable(tester, items);
    await tester.tap(find.text("Name"));
    await tester.pumpAndSettle();

    await tester.tap(find.text("fig"));
    await tester.pumpAndSettle();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.tap(find.text("plum"));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();

    expect(notifier.checked.value, {"fig", "pear", "plum"});
  });

  testWidgets("checks all rows and none", (tester) async {
    await pumpTable(tester, items);
    notifier.toggle("fig");
    await tester.pump();
    expect(find.text("1 of 4 selected"), findsOneWidget);
    expect(tester.widget<Checkbox>(find.byType(Checkbox).first).value, isNull);

    await tester.tap(find.byType(Checkbox).first);
    await tester.pumpAndSettle();
    expect(notifier.checked.value, items.toSet());

    await tester.tap(find.text("4 of 4 selected"));
    await tester.pumpAndSettle();
    expect(notifier.checked.value, isEmpty);
    expect(find.text("Select all"), findsOneWidget);
  });

  testWidgets("checked rows stay checked when the items change",
      (tester) async {
    await pumpTable(tester, items);
    await tester.tap(find.text("fig"));
    await tester.pumpAndSettle();

    await pumpTable(tester, ["kiwi", ...items]);
    await tester.pumpAndSettle();
    expect(find.text("1 of 5 selected"), findsOneWidget);
  });

  testWidgets("a single row has nothing to select all of", (tester) async {
    await pumpTable(tester, ["fig"]);
    expect(find.byType(Checkbox), findsOneWidget);
    expect(find.text("Select all"), findsNothing);
  });
}
