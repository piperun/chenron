import "package:chenron/components/tables/item_table.dart";
import "package:chenron/features/create/link/models/link_entry.dart";
import "package:chenron/features/create/link/renderers/link_column_builder.dart";
import "package:chenron/notifiers/item_table_notifier.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  const entry = LinkEntry(
    key: ValueKey("a"),
    url: "https://a.example",
    tags: ["dart"],
    folderIds: ["f1"],
    isArchived: true,
  );

  testWidgets("shows a link with its tags, folders and actions",
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final notifier = ItemTableNotifier();
    addTearDown(notifier.dispose);
    final edited = <Key>[];
    final deleted = <Key>[];

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ItemTable<LinkEntry>(
          label: "Links",
          items: const [entry],
          idOf: (entry) => entry.key,
          columns: LinkColumnBuilder.build(
            folderNames: const {"f1": "Reading"},
            globalTags: const {"dart", "global"},
            onEdit: edited.add,
            onDelete: deleted.add,
          ),
          sortKeys: LinkColumnBuilder.sortKeys,
          notifier: notifier,
        ),
      ),
    ));

    expect(find.text("https://a.example"), findsOneWidget);
    expect(find.text("#dart"), findsOneWidget, reason: "not once per source");
    expect(find.text("#global"), findsOneWidget);
    expect(find.text("Reading"), findsOneWidget);
    expect(find.text("Yes"), findsOneWidget);

    await tester.tap(find.byTooltip("Edit"));
    await tester.tap(find.byTooltip("Delete"));
    expect(edited, [entry.key]);
    expect(deleted, [entry.key]);
    expect(notifier.checked.value, isEmpty, reason: "a button isn't the row");
  });
}
