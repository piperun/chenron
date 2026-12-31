import "package:database/database.dart";
import "package:database/features.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter_test/flutter_test.dart";
import "package:chenron/shared/ui/folder_picker.dart";
import "package:chenron_mockups/chenron_mockups.dart";
import "package:signals/signals.dart";
import "package:get_it/get_it.dart";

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
    await mockDb.setup(setupOnInit: true);

    if (GetIt.I.isRegistered<Signal<AppDatabaseLifecycle>>()) {
      await GetIt.I.reset();
    }

    final mockHandler = _MockAppDatabaseLifecycle(mockDb.database);
    GetIt.I.registerSingleton<Signal<AppDatabaseLifecycle>>(
      signal<AppDatabaseLifecycle>(mockHandler),
    );
  });

  tearDown(() async {
    await mockDb.dispose();
    if (GetIt.I.isRegistered<Signal<AppDatabaseLifecycle>>()) {
      await GetIt.I.reset();
    }
  });

  Folder makeFolder(String id, String title) {
    return Folder(
      id: id,
      title: title,
      description: "",
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
  }

  Widget buildPicker({
    List<Folder>? initialFolders,
    void Function(List<Folder>)? onFoldersSelected,
  }) {
    return MaterialApp(
      home: Scaffold(
        body: FolderPicker(
          initialFolders: initialFolders,
          onFoldersSelected: onFoldersSelected ?? (_) {},
        ),
      ),
    );
  }

  group("FolderPicker with initialFolders", () {
    testWidgets("displays initial folders as chips", (tester) async {
      await tester.pumpWidget(
          buildPicker(initialFolders: [makeFolder("id-1", "My Folder")]));
      await tester.pumpAndSettle();

      expect(find.text("My Folder"), findsOneWidget);
      expect(find.text("Add Folder"), findsOneWidget);
    });

    testWidgets("displays multiple initial folders", (tester) async {
      await tester.pumpWidget(buildPicker(initialFolders: [
        makeFolder("id-1", "Folder One"),
        makeFolder("id-2", "Folder Two"),
      ]));
      await tester.pumpAndSettle();

      expect(find.text("Folder One"), findsOneWidget);
      expect(find.text("Folder Two"), findsOneWidget);
    });

    testWidgets("does not call onFoldersSelected during init",
        (tester) async {
      bool wasCalled = false;
      await tester.pumpWidget(buildPicker(
        initialFolders: [makeFolder("id-1", "Test")],
        onFoldersSelected: (_) => wasCalled = true,
      ));
      await tester.pumpAndSettle();

      expect(wasCalled, false);
    });

    testWidgets("shows delete icon only when multiple folders selected",
        (tester) async {
      await tester.pumpWidget(
          buildPicker(initialFolders: [makeFolder("id-1", "Solo")]));
      await tester.pumpAndSettle();

      final chip = tester.widget<Chip>(find.byType(Chip));
      expect(chip.onDeleted, isNull);
    });

    testWidgets("renders Selected Folders label", (tester) async {
      await tester.pumpWidget(
          buildPicker(initialFolders: [makeFolder("id-1", "Test")]));
      await tester.pumpAndSettle();

      expect(find.text("Selected Folders"), findsOneWidget);
    });
  });

  group("FolderPicker without initialFolders", () {
    testWidgets("selects and reports the default folder", (tester) async {
      await mockDb.createTestFolder(title: "AAA sorts first");

      List<Folder>? selected;
      await tester.pumpWidget(buildPicker(
        onFoldersSelected: (folders) => selected = folders,
      ));
      await tester.pumpAndSettle();

      expect(find.widgetWithText(Chip, "Default"), findsOneWidget);
      expect(selected!.map((f) => f.title), ["Default"]);
    });

    for (final readOnly in [true, false]) {
      testWidgets("leaves the selection empty when that is allowed "
          "(readOnly: $readOnly)", (tester) async {
        bool wasCalled = false;
        await tester.pumpWidget(MaterialApp(
          home: Scaffold(
            body: FolderPicker(
              allowEmpty: true,
              readOnly: readOnly,
              onFoldersSelected: (_) => wasCalled = true,
            ),
          ),
        ));
        await tester.pumpAndSettle();

        expect(find.byType(Chip), findsNothing);
        expect(wasCalled, isFalse);
      });
    }
  });

  group("FolderPicker typing", () {
    final input = find.byKey(const Key("folder_folder_input"));

    Iterable<String> chips(WidgetTester tester) => tester
        .widgetList<Chip>(find.byType(Chip))
        .map((chip) => (chip.label as Text).data!);

    testWidgets("Enter adds the best match and keeps the focus",
        (tester) async {
      await mockDb.createTestFolder(title: "Work Projects");
      await tester.pumpWidget(
          buildPicker(initialFolders: [makeFolder("id-1", "My Folder")]));
      await tester.pumpAndSettle();

      await tester.enterText(input, "proj");
      await tester.pumpAndSettle();
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(chips(tester), ["My Folder", "Work Projects"]);
      final field = tester.state<EditableTextState>(
          find.descendant(of: input, matching: find.byType(EditableText)));
      expect(field.widget.focusNode.hasFocus, isTrue);
      expect(field.widget.controller.text, isEmpty);
    });

    testWidgets("says so when nothing matches", (tester) async {
      await tester.pumpWidget(
          buildPicker(initialFolders: [makeFolder("id-1", "My Folder")]));
      await tester.pumpAndSettle();

      await tester.enterText(input, "nowhere");
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(find.textContaining("No other folder matches"), findsOneWidget);
      expect(chips(tester), ["My Folder"]);
    });

    testWidgets("the first pick replaces the automatic default, later ones add",
        (tester) async {
      await mockDb.createTestFolder(title: "Work Projects");
      await mockDb.createTestFolder(title: "Recipes");
      await tester.pumpWidget(buildPicker());
      await tester.pumpAndSettle();
      expect(chips(tester), ["Default"]);

      await tester.tap(
          find.byKey(const Key("folder_folder_suggestion_Work Projects")));
      await tester.pumpAndSettle();
      expect(chips(tester), ["Work Projects"]);

      await tester
          .tap(find.byKey(const Key("folder_folder_suggestion_Recipes")));
      await tester.pumpAndSettle();
      expect(chips(tester), ["Work Projects", "Recipes"]);
    });

    testWidgets("never offers a folder itself or what is below it",
        (tester) async {
      final parent = await mockDb.createTestFolder(title: "Parent folder");
      final child = await mockDb.createTestFolder(title: "Child folder");
      await mockDb.createTestFolder(title: "Other folder");
      await mockDb.database.addItemToFolder(
        itemId: child,
        folderId: parent,
        type: FolderItemType.folder,
      );
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: FolderPicker(
            allowEmpty: true,
            movingFolderId: parent,
            onFoldersSelected: (_) {},
          ),
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.text("Other folder"), findsOneWidget);
      expect(find.text("Parent folder"), findsNothing);
      expect(find.text("Child folder"), findsNothing);

      await tester.tap(find.text("Add Folder"));
      await tester.pumpAndSettle();
      expect(find.byType(CheckboxListTile), findsNWidgets(2));
      expect(find.widgetWithText(CheckboxListTile, "Other folder"),
          findsOneWidget);
      expect(find.widgetWithText(CheckboxListTile, "Default"), findsOneWidget);
    });
  });

  group("FolderPicker chip interaction", () {
    testWidgets("removes folder chip when delete tapped (multi-select)",
        (tester) async {
      final folders = [
        makeFolder("id-1", "Folder A"),
        makeFolder("id-2", "Folder B"),
      ];

      List<Folder>? updatedFolders;
      await tester.pumpWidget(buildPicker(
        initialFolders: folders,
        onFoldersSelected: (f) => updatedFolders = f,
      ));
      await tester.pumpAndSettle();

      // Find the delete icon on "Folder A" chip
      final chipA = find.widgetWithText(Chip, "Folder A");
      final deleteIcon = find.descendant(
        of: chipA,
        matching: find.byIcon(Icons.cancel),
      );
      await tester.tap(deleteIcon);
      await tester.pumpAndSettle();

      expect(updatedFolders, isNotNull);
      expect(updatedFolders!.length, 1);
      expect(updatedFolders!.first.title, "Folder B");
    });
  });

  group("FolderSelectionDialog", () {
    testWidgets("opens selection dialog when Add Folder tapped",
        (tester) async {
      await tester.pumpWidget(buildPicker());
      await tester.pumpAndSettle();

      await tester.tap(find.text("Add Folder"));
      await tester.pumpAndSettle();

      expect(find.text("Select Folders"), findsOneWidget);
      expect(find.text("Search folders..."), findsOneWidget);
    });

    testWidgets("Cancel closes dialog without changes", (tester) async {
      int callCount = 0;
      await tester.pumpWidget(buildPicker(
        onFoldersSelected: (_) => callCount++,
      ));
      await tester.pumpAndSettle();

      final initialCount = callCount;

      await tester.tap(find.text("Add Folder"));
      await tester.pumpAndSettle();

      await tester.tap(find.text("Cancel"));
      await tester.pumpAndSettle();

      expect(callCount, initialCount);
    });

    testWidgets("prevents deselecting last folder", (tester) async {
      await tester.pumpWidget(buildPicker());
      await tester.pumpAndSettle();

      await tester.tap(find.text("Add Folder"));
      await tester.pumpAndSettle();

      // "Default" is the only folder and should be checked
      final checkbox = find.byType(CheckboxListTile).first;
      await tester.tap(checkbox);
      await tester.pumpAndSettle();

      // Should still be checked (minimum 1 required)
      final checkboxWidget =
          tester.widget<CheckboxListTile>(checkbox);
      expect(checkboxWidget.value, true);
    });
  });

  group("FolderPicker lifecycle", () {
    testWidgets("disposes without errors", (tester) async {
      await tester.pumpWidget(
          buildPicker(initialFolders: [makeFolder("id-1", "Test")]));
      await tester.pumpAndSettle();

      await tester.pumpWidget(const MaterialApp(home: Scaffold()));
      await tester.pumpAndSettle();
    });
  });
}