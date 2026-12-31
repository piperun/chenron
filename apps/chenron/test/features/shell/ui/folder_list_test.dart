import "package:chenron/features/shell/models/folder_tree.dart";
import "package:chenron/features/shell/ui/widgets/folder_list.dart";
import "package:database/database.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:forrest/forrest.dart";
import "package:material_ui/material_ui.dart";
import "package:mood_ui/mood_ui.dart";

Folder _folder(String id, {int? color}) => Folder(
      id: id,
      title: id,
      description: "",
      color: color,
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );

void main() {
  late TreeController<FolderPath> openFolders;
  late List<String> opened;

  setUp(() {
    openFolders = TreeController<FolderPath>();
    opened = [];
  });

  tearDown(() => openFolders.dispose());

  final folders = [
    _folder("Code", color: 0xFF1E88E5),
    _folder("Dart"),
    _folder("Flutter"),
    _folder("Travel"),
  ];
  const nested = {
    "Code": ["Dart"],
    "Dart": ["Flutter"],
  };

  Future<void> show(
    WidgetTester tester, {
    List<Folder>? all,
    Map<String, List<String>> subfolderIds = nested,
    Map<String, Map<FolderItemType, int>> counts = const {},
    String filter = "",
    bool isExtended = true,
    bool isLoading = false,
  }) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: isExtended ? 280 : 72,
            child: FolderList(
              isLoading: isLoading,
              folders: all ?? folders,
              subfolderIds: subfolderIds,
              counts: counts,
              filterTerm: filter,
              controller: openFolders,
              isExtended: isExtended,
              onToggleExtended: () {},
              onFolderSelected: opened.add,
            ),
          ),
        ),
      ),
    ));
    if (!isLoading) await tester.pumpAndSettle();
  }

  Finder arrow(FolderPath path) => find.byKey(Tree.disclosureKey(path));
  const code = FolderPath.root("Code");

  List<String> titles(WidgetTester tester) => [
        for (final text in tester.widgetList<Text>(find.byType(Text)))
          if (folders.any((folder) => folder.title == text.data)) text.data!,
      ];

  testWidgets("opens and closes the folders in a folder", (tester) async {
    await show(tester);
    expect(titles(tester), ["Code", "Travel"]);

    await tester.tap(arrow(code));
    await tester.pumpAndSettle();
    expect(titles(tester), ["Code", "Dart", "Travel"]);
    await tester.tap(arrow(code / "Dart"));
    await tester.pumpAndSettle();
    expect(titles(tester), ["Code", "Dart", "Flutter", "Travel"]);

    await tester.tap(arrow(code));
    await tester.pumpAndSettle();
    expect(titles(tester), ["Code", "Travel"]);
    expect(opened, isEmpty);
  });

  testWidgets("a click on a folder selects it, not its place", (tester) async {
    openFolders.reveal([code]);
    await show(tester);

    await tester.tap(find.text("Code"));
    await tester.tap(find.text("Dart"));
    expect(opened, ["Code", "Dart"]);
  });

  testWidgets("the keyboard opens folders and selects them", (tester) async {
    await show(tester);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(titles(tester), ["Code", "Dart", "Travel"]);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(opened, ["Dart"]);
  });

  testWidgets("a filter opens the way to its matches and closes it again",
      (tester) async {
    await show(tester);
    await show(tester, filter: "flut");
    expect(titles(tester), ["Code", "Dart", "Flutter"]);

    await show(tester, filter: "flutt");
    expect(titles(tester), ["Code", "Dart", "Flutter"]);

    await show(tester, filter: "rust");
    expect(find.text("No folders match 'rust'"), findsOneWidget);

    await show(tester);
    expect(titles(tester), ["Code", "Travel"]);
  });

  testWidgets("a filter doesn't close what was open", (tester) async {
    openFolders.reveal([code]);
    await show(tester);
    await show(tester, filter: "travel");
    expect(titles(tester), ["Travel"]);

    await show(tester);
    expect(titles(tester), ["Code", "Dart", "Travel"]);
  });

  testWidgets("what is open stays open when numbers change", (tester) async {
    openFolders.reveal([code]);
    await show(tester);
    await show(tester, counts: {
      "Code": {FolderItemType.link: 12, FolderItemType.document: 0},
    });

    expect(titles(tester), ["Code", "Dart", "Travel"]);
    expect(find.text("12"), findsOneWidget);
    expect(find.text("0"), findsNothing);
  });

  testWidgets("shows folders in their colour", (tester) async {
    await show(tester);
    final icons = tester.widgetList<Icon>(find.byIcon(Icons.folder)).toList();
    final primary =
        Theme.of(tester.element(find.text("Code"))).colorScheme.primary;
    expect(icons.map((icon) => icon.color), [const Color(0xFF1E88E5), primary]);
  });

  testWidgets("has no arrows without folders in folders", (tester) async {
    await show(tester, subfolderIds: const {});
    expect(titles(tester), ["Code", "Dart", "Flutter", "Travel"]);
    expect(find.byType(TreeDisclosureGlyph), findsNothing);
  });

  testWidgets("collapsed, folders are icons with a name to hover",
      (tester) async {
    openFolders.reveal([code]);
    await show(tester, isExtended: false);

    expect(titles(tester), isEmpty);
    expect(find.byIcon(Icons.folder), findsNWidgets(3));
    expect(
      find.byWidgetPredicate((w) => w is MoodTooltip && w.message == "Dart"),
      findsOneWidget,
    );
    await tester.tap(find.byIcon(Icons.folder).at(1));
    expect(opened, ["Dart"]);
  });

  testWidgets("very deep folders still fit", (tester) async {
    final deep = [for (var i = 0; i < 40; i++) _folder("Folder number $i")];
    var path = FolderPath.root(deep.first.id);
    final paths = [path];
    for (final folder in deep.skip(1)) {
      paths.add(path = path / folder.id);
    }
    openFolders.reveal(paths);
    final subfolderIds = {
      for (var i = 0; i < 39; i++) deep[i].id: [deep[i + 1].id],
    };
    final counts = {
      for (final folder in deep)
        folder.id: {for (final type in FolderItemType.values) type: 1234},
    };

    for (final isExtended in [true, false]) {
      await show(tester,
          all: deep,
          subfolderIds: subfolderIds,
          counts: counts,
          isExtended: isExtended);
      await tester.drag(find.byType(FolderList), const Offset(0, -5000));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets("says that there are no folders, and that it is loading",
      (tester) async {
    await show(tester, all: const []);
    expect(find.textContaining("No folders yet"), findsOneWidget);
    await show(tester, isLoading: true);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });
}
