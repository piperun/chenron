import "package:chenron/shared/item_detail/item_detail_dialog.dart";
import "package:chenron_mockups/chenron_mockups.dart";
import "package:database/database.dart";
import "package:database/features.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter_test/flutter_test.dart";
import "package:get_it/get_it.dart";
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

  setUpAll(installTestLogger);

  setUp(() async {
    mockDb = MockDatabaseHelper();
    await mockDb.setup();
    await GetIt.I.reset();
    GetIt.I.registerSingleton<Signal<AppDatabaseLifecycle>>(
      signal<AppDatabaseLifecycle>(_MockAppDatabaseLifecycle(mockDb.database)),
    );
  });

  tearDown(() async {
    await mockDb.dispose();
    await GetIt.I.reset();
  });

  Future<void> open(WidgetTester tester, String folderId) async {
    tester.view.physicalSize = const Size(1400, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ItemDetailDialog(
          itemId: folderId,
          itemType: FolderItemType.folder,
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  Future<List<String>> parentsOf(String id) async =>
      (await mockDb.database.getParentFolders(itemId: id))
          .map((f) => f.title)
          .toList();

  testWidgets("looking at a top-level folder doesn't file it anywhere",
      (tester) async {
    final id = await mockDb.createTestFolder(title: "Top level");
    final defaultId = (await mockDb.database.getDefaultFolderId())!;

    await open(tester, id);
    expect(await parentsOf(id), isEmpty);

    // Used to put the default folder inside itself.
    await tester.pumpWidget(const SizedBox());
    await open(tester, defaultId);
    expect(await parentsOf(defaultId), isEmpty);
  });

  testWidgets("adds suggested tags and folders with one click each",
      (tester) async {
    final id = await mockDb.createTestFolder(title: "Flutter stuff");
    await mockDb.createTestFolder(title: "Programming");
    await mockDb.database.addTag("coding");
    await open(tester, id);
    await tester.tap(find.byTooltip("Edit"));
    await tester.pumpAndSettle();

    await tester
        .tap(find.byKey(const Key("item_detail_tag_suggestion_coding")));
    await tester.pumpAndSettle();
    await tester
        .tap(find.byKey(const Key("folder_folder_suggestion_Programming")));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(InputChip, "#coding"), findsOneWidget);
    expect(await parentsOf(id), ["Programming"]);
  });
}
