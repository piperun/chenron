import "package:chenron/features/create/folder/pages/create_folder.dart";
import "package:chenron_mockups/chenron_mockups.dart";
import "package:database/database.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:get_it/get_it.dart";
import "package:signals/signals.dart";

import "../../../support/shortcuts.dart";

class _MockAppDatabaseLifecycle extends AppDatabaseLifecycle {
  final AppDatabase _injected;

  _MockAppDatabaseLifecycle(this._injected);

  @override
  AppDatabase get database => _injected;

  @override
  AppDatabase get appDatabase => _injected;
}

void main() {
  late MockDatabaseHelper mockDb;

  setUpAll(installTestLogger);

  setUp(() async {
    mockDb = MockDatabaseHelper();
    await mockDb.setup();
    await GetIt.I.reset();
    GetIt.I.registerSingleton<Signal<AppDatabaseLifecycle>>(
      signal(_MockAppDatabaseLifecycle(mockDb.database)),
    );
  });

  tearDown(() async {
    await mockDb.dispose();
    await GetIt.I.reset();
  });

  testWidgets("Ctrl+S saves the folder once it is complete", (tester) async {
    var saves = 0;
    await tester.pumpWidget(MaterialApp(
      home: CreateFolderPage(
        hideAppBar: true,
        onClose: () {},
        onSaved: () => saves++,
      ),
    ));
    await tester.pumpAndSettle();
    Future<List<String>> titles() async =>
        (await mockDb.database.select(mockDb.database.folders).get())
            .map((folder) => folder.title)
            .toList();
    final before = await titles();

    await pressShortcut(tester, LogicalKeyboardKey.keyS);
    await tester.pumpAndSettle();
    expect(await titles(), before);

    await tester.enterText(
        find.byKey(const Key("create_folder_title_input")), "Recipes");
    await tester.pumpAndSettle();
    // The second one comes while the first is still saving.
    await pressShortcut(tester, LogicalKeyboardKey.keyS);
    await pressShortcut(tester, LogicalKeyboardKey.keyS);
    await tester.pumpAndSettle();

    expect(await titles(), [...before, "Recipes"]);
    expect(saves, 1);
  });
}
