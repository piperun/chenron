import "package:flutter/material.dart";
import "package:flutter_test/flutter_test.dart";
import "package:chenron/features/create/link/pages/create_link.dart";
import "package:chenron/features/settings/service/config_service.dart";
import "package:chenron_mockups/chenron_mockups.dart";
import "package:database/database.dart";
import "package:database/features.dart";
import "package:flutter/services.dart";
import "package:signals/signals.dart";
import "package:get_it/get_it.dart";
import "package:drift/native.dart";

import "../../../support/leaks.dart";
import "../../../support/shortcuts.dart";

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

class _MockConfigDatabaseLifecycle extends ConfigDatabaseLifecycle {
  final ConfigDatabase _injected;

  _MockConfigDatabaseLifecycle(this._injected);

  @override
  ConfigDatabase get configDatabase => _injected;
}

void main() {
  setUpAll(() {
    installFakePathProvider();
    installTestLogger();
  });

  group("CreateLinkPage Tests", () {
    late MockDatabaseHelper mockDb;

    setUp(() async {
      mockDb = MockDatabaseHelper();
      await mockDb.setup(setupOnInit: true);

      if (GetIt.I.isRegistered<Signal<AppDatabaseLifecycle>>()) {
        await GetIt.I.reset();
      }

      final mockHandler = _MockAppDatabaseLifecycle(mockDb.database);
      GetIt.I.registerSingleton<Signal<AppDatabaseLifecycle>>(
        signal(mockHandler),
      );
    });

    tearDown(() async {
      await mockDb.dispose();
      if (GetIt.I.isRegistered<Signal<AppDatabaseLifecycle>>()) {
        await GetIt.I.reset();
      }
    });

    Future<void> pumpPage(
      WidgetTester tester, {
      bool hideAppBar = false,
      VoidCallback? onClose,
      VoidCallback? onSaved,
      ValueChanged<bool>? onValidationChanged,
      ValueChanged<VoidCallback>? onSaveCallbackReady,
    }) async {
      // Wider viewport to avoid Row overflow in link_table_section.
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      await tester.pumpWidget(MaterialApp(
        home: CreateLinkPage(
          hideAppBar: hideAppBar,
          onClose: onClose,
          onSaved: onSaved,
          onValidationChanged: onValidationChanged,
          onSaveCallbackReady: onSaveCallbackReady,
        ),
      ));
      // Use pump with duration — signals may keep emitting.
      await tester.pump(const Duration(milliseconds: 500));
    }

    /// Lets the reachability check of added links time out.
    Future<void> finishValidation(WidgetTester tester) =>
        tester.pump(const Duration(seconds: 4));

    group("Rendering", () {
      testWidgets("shows AppBar with title", (tester) async {
        await pumpPage(tester);

        expect(find.text("Add Links"), findsOneWidget);
        expect(find.byType(AppBar), findsOneWidget);
      });

      testWidgets("hides AppBar when hideAppBar is true", (tester) async {
        await pumpPage(tester, hideAppBar: true);

        expect(find.byType(AppBar), findsNothing);
      });

      testWidgets("shows Target Folders section", (tester) async {
        await pumpPage(tester);

        expect(find.text("Target Folders"), findsOneWidget);
      });

      testWidgets("shows link input area", (tester) async {
        await pumpPage(tester);

        expect(find.byType(TextField), findsWidgets);
      });

      testWidgets("shows archive toggle", (tester) async {
        await pumpPage(tester);

        expect(find.textContaining("Archive"), findsWidgets);
      });

      testWidgets("shows global tags section", (tester) async {
        await pumpPage(tester);

        expect(find.text("Global Tags"), findsOneWidget);
      });
    });

    group("URL Input", () {
      testWidgets("can add a valid URL", (tester) async {
        await pumpPage(tester);

        await tester.enterText(
            find.byKey(const Key("link_input_single_url_field")),
            "https://example.com");
        await tester.tap(find.byKey(const Key("link_input_add_button")));
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text("Prepared Links (1)"), findsOneWidget);
        await finishValidation(tester);
      }, experimentalLeakTesting: ignoreGridLeaks);
    });

    group("Duplicate URL rejection", () {
      testWidgets("shows error when adding same URL twice", (tester) async {
        await pumpPage(tester);

        final urlField = find.byKey(const Key("link_input_single_url_field"));
        final addButton = find.byKey(const Key("link_input_add_button"));

        // Add first URL
        await tester.enterText(urlField, "https://example.com");
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(addButton);
        await tester.pump(const Duration(milliseconds: 300));

        // Try adding the same URL again
        await tester.enterText(urlField, "https://example.com");
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(addButton);
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text("This URL has already been added"), findsOneWidget);
        await finishValidation(tester);
      }, experimentalLeakTesting: ignoreGridLeaks);

      testWidgets("allows adding different URLs", (tester) async {
        await pumpPage(tester);

        final urlField = find.byKey(const Key("link_input_single_url_field"));
        final addButton = find.byKey(const Key("link_input_add_button"));

        await tester.enterText(urlField, "https://one.com");
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(addButton);
        await tester.pump(const Duration(milliseconds: 300));

        await tester.enterText(urlField, "https://two.com");
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(addButton);
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text("This URL has already been added"), findsNothing);
        await finishValidation(tester);
      }, experimentalLeakTesting: ignoreGridLeaks);
    });

    group("Filing without the mouse", () {
      final urlField = find.byKey(const Key("link_input_single_url_field"));

      EditableText editable(WidgetTester tester, Finder field) =>
          tester.widget<EditableText>(find.descendant(
              of: field, matching: find.byType(EditableText)));

      /// Loading and then showing something takes a frame each.
      Future<void> settle(WidgetTester tester) async {
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
      }

      Future<void> enter(WidgetTester tester) async {
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await settle(tester);
      }

      testWidgets("starts in the URL field and stays there", (tester) async {
        await pumpPage(tester);
        expect(editable(tester, urlField).focusNode.hasFocus, isTrue);

        tester.testTextInput.enterText("https://example.com");
        await enter(tester);

        expect(find.text("Prepared Links (1)"), findsOneWidget);
        expect(editable(tester, urlField).controller.text, isEmpty);
        expect(editable(tester, urlField).focusNode.hasFocus, isTrue);
        await finishValidation(tester);
      }, experimentalLeakTesting: ignoreGridLeaks);

      testWidgets("keeps a rejected URL so it can be corrected",
          (tester) async {
        await pumpPage(tester);
        tester.testTextInput.enterText("htps:/typo.example/long/path");
        await enter(tester);

        expect(find.text("Prepared Links (0)"), findsOneWidget);
        expect(editable(tester, urlField).controller.text,
            "htps:/typo.example/long/path");
      });

      testWidgets("completes inline tags with the ones used on that site",
          (tester) async {
        await mockDb.database.createLink(
          link: "https://code.example.com/a",
          tags: [Metadata(value: "code", type: MetadataTypeEnum.tag)],
        );
        await mockDb.database.createLink(
          link: "https://cooking.example.com/a",
          tags: [Metadata(value: "food", type: MetadataTypeEnum.tag)],
        );
        await pumpPage(tester);

        tester.testTextInput.enterText("https://code.example.com/b ");
        await settle(tester);
        tester.testTextInput.enterText("https://code.example.com/b #");
        await settle(tester);
        expect(find.text("used on this site"), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await settle(tester);
        expect(editable(tester, urlField).controller.text,
            "https://code.example.com/b #code ");

        await enter(tester);
        expect(find.text("Prepared Links (1)"), findsOneWidget);
        await finishValidation(tester);
      }, experimentalLeakTesting: ignoreGridLeaks);

      testWidgets("suggests the folder and tags of links from the same site",
          (tester) async {
        final code = await mockDb.createTestFolder(title: "Coding");
        final link = await mockDb.database.createLink(
          link: "https://code.example.com/a",
          tags: [Metadata(value: "code", type: MetadataTypeEnum.tag)],
        );
        await mockDb.database.addItemToFolder(
          itemId: link.linkId,
          folderId: code,
          type: FolderItemType.link,
        );
        final other = await mockDb.createTestFolder(title: "Bigger");
        for (var i = 0; i < 3; i++) {
          final item =
              await mockDb.database.createLink(link: "https://$i.example.com");
          await mockDb.database.addItemToFolder(
            itemId: item.linkId,
            folderId: other,
            type: FolderItemType.link,
          );
        }
        await pumpPage(tester);
        await settle(tester);
        final suggestions = find.descendant(
          of: find.byKey(const Key("link_folder_picker")),
          matching: find.byWidgetPredicate((w) =>
              w is ActionChip && "${w.key}".contains("folder_suggestion")),
        );
        String first() =>
            ((tester.widget<ActionChip>(suggestions.first)).label as Text)
                .data!;
        expect(first(), "Bigger");

        tester.testTextInput.enterText("https://code.example.com/b");
        await enter(tester);
        expect(first(), "Coding");

        // One click each files it: the folder replaces the preselected
        // default, the tag goes to every link.
        await tester.tap(suggestions.first);
        await settle(tester);
        await tester
            .tap(find.byKey(const Key("global_tags_tag_suggestion_code")));
        await settle(tester);
        await tester.tap(find.byKey(const Key("create_link_save_button")));
        await settle(tester);

        final folder = (await mockDb.getFolder(code))!;
        expect(
          folder.items.whereType<LinkItem>().map((i) => i.url),
          unorderedEquals(["https://code.example.com/a", "https://code.example.com/b"]),
        );
        final saved = await (mockDb.database.select(mockDb.database.links)
              ..where((l) => l.path.equals("https://code.example.com/b")))
            .getSingle();
        expect(
          (await mockDb.database.getParentFolders(itemId: saved.id))
              .map((f) => f.title),
          ["Coding"],
        );
        await finishValidation(tester);
      }, experimentalLeakTesting: ignoreGridLeaks);
    });

    group("Archiving", () {
      Future<void> useSettings({
        required bool archiveNewLinks,
        String? keys,
      }) async {
        final configDb = ConfigDatabase(
          queryExecutor: NativeDatabase.memory(),
          setupOnInit: true,
        );
        addTearDown(configDb.close);
        await configDb.setup();
        await configDb.updateUserConfig(
          id: (await configDb.getUserConfig())!.data.id,
          defaultArchiveOrg: archiveNewLinks,
          archiveOrgS3AccessKey: keys,
          archiveOrgS3SecretKey: keys,
        );
        GetIt.I.registerSingleton<Signal<ConfigDatabaseLifecycle>>(
          signal(_MockConfigDatabaseLifecycle(configDb)),
        );
        GetIt.I.registerLazySingleton<ConfigService>(ConfigService.new);
      }

      final toggle = find.descendant(
        of: find.byKey(const Key("archive_toggle_switch")),
        matching: find.byType(Switch),
      );
      bool isOn(WidgetTester tester) => tester.widget<Switch>(toggle).value;

      /// Adds a link, saves it and returns what is queued for archive.org.
      Future<List<String>> save(WidgetTester tester) async {
        await tester.enterText(
          find.byKey(const Key("link_input_single_url_field")),
          "https://code.example.com/a",
        );
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(find.byKey(const Key("create_link_save_button")));
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
        final jobs = await mockDb.database.getAllBackgroundJobs();
        await finishValidation(tester);
        return jobs.map((job) => job.url).toList();
      }

      testWidgets("can't be switched on without keys", (tester) async {
        await useSettings(archiveNewLinks: true);
        await pumpPage(tester);

        expect(isOn(tester), isFalse);
        expect(tester.widget<Switch>(toggle).onChanged, isNull);
        expect(await save(tester), isEmpty);
      }, experimentalLeakTesting: ignoreGridLeaks);

      testWidgets("nothing is archived while it is off", (tester) async {
        await useSettings(archiveNewLinks: false, keys: "key");
        await pumpPage(tester);

        expect(isOn(tester), isFalse);
        expect(await save(tester), isEmpty);
      }, experimentalLeakTesting: ignoreGridLeaks);

      testWidgets("follows the setting for new links", (tester) async {
        await useSettings(archiveNewLinks: true, keys: "key");
        await pumpPage(tester);

        expect(isOn(tester), isTrue);
        expect(await save(tester), ["https://code.example.com/a"]);
      }, experimentalLeakTesting: ignoreGridLeaks);

      testWidgets("the page's switch overrides the setting", (tester) async {
        await useSettings(archiveNewLinks: true, keys: "key");
        await pumpPage(tester);
        await tester.ensureVisible(toggle);
        await tester.tap(toggle);
        await tester.pump(const Duration(milliseconds: 300));

        expect(isOn(tester), isFalse);
        expect(await save(tester), isEmpty);
      }, experimentalLeakTesting: ignoreGridLeaks);
    });

    group("Ctrl+S", () {
      final urlField = find.byKey(const Key("link_input_single_url_field"));

      Future<List<String>> savedUrls() async =>
          (await mockDb.database.select(mockDb.database.links).get())
              .map((link) => link.path)
              .toList();

      Future<void> pressSave(WidgetTester tester) async {
        await pressShortcut(tester, LogicalKeyboardKey.keyS);
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
      }

      testWidgets("saves, with the URL that is still in the field",
          (tester) async {
        var saves = 0;
        await pumpPage(tester, hideAppBar: true, onSaved: () => saves++);
        await tester.enterText(urlField, "https://a.example.com");
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pump(const Duration(milliseconds: 100));
        await tester.enterText(urlField, "https://b.example.com #dart");
        await pressSave(tester);
        await pressSave(tester);

        expect(await savedUrls(),
            unorderedEquals(["https://a.example.com", "https://b.example.com"]));
        expect(saves, 1);
        await finishValidation(tester);
      }, experimentalLeakTesting: ignoreGridLeaks);

      testWidgets("saves nothing while the URL is wrong", (tester) async {
        var saves = 0;
        await pumpPage(tester, hideAppBar: true, onSaved: () => saves++);
        await tester.enterText(urlField, "https://a.example.com");
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pump(const Duration(milliseconds: 100));
        await tester.enterText(urlField, "not a url");
        await pressSave(tester);

        expect(await savedUrls(), isEmpty);
        expect(saves, 0);
        expect(find.text("not a url"), findsOneWidget);

        await tester.enterText(urlField, "");
        await pressSave(tester);
        expect(await savedUrls(), ["https://a.example.com"]);
        await finishValidation(tester);
      }, experimentalLeakTesting: ignoreGridLeaks);

      testWidgets("does nothing on an empty page", (tester) async {
        var saves = 0;
        await pumpPage(tester, hideAppBar: true, onSaved: () => saves++);
        await pressSave(tester);

        expect(saves, 0);
      });
    });

    group("Validation callbacks", () {
      testWidgets("onValidationChanged receives false initially",
          (tester) async {
        bool? isValid;
        await pumpPage(tester,
            hideAppBar: true,
            onValidationChanged: (valid) => isValid = valid);

        expect(isValid, false);
      });

      testWidgets("onSaveCallbackReady receives callback", (tester) async {
        VoidCallback? saveCallback;
        await pumpPage(tester,
            hideAppBar: true,
            onSaveCallbackReady: (cb) => saveCallback = cb);

        expect(saveCallback, isNotNull);
      });
    });
  });
}
