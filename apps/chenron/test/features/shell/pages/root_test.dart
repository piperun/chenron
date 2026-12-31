import "package:cache_manager/cache_manager.dart";
import "package:chenron/components/search_field.dart";
import "package:chenron/features/create/link/pages/create_link.dart";
import "package:chenron/features/settings/coordinator/settings_coordinator.dart";
import "package:chenron/features/settings/pages/configuration.dart";
import "package:chenron/features/settings/service/config_service.dart";
import "package:chenron/features/settings/service/data_settings_service.dart";
import "package:chenron/features/shell/pages/root.dart";
import "package:chenron/features/theme/state/theme_manager.dart";
import "package:chenron/features/theme/state/theme_notifier.dart";
import "package:chenron/features/theme/state/theme_options_store.dart";
import "package:chenron/shared/shortcuts/app_shortcuts.dart";
import "package:chenron_mockups/chenron_mockups.dart";
import "package:database/database.dart";
import "package:drift/native.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:get_it/get_it.dart";
import "package:shared_preferences/shared_preferences.dart";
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

class _MockConfigDatabaseLifecycle extends ConfigDatabaseLifecycle {
  final ConfigDatabase _injected;

  _MockConfigDatabaseLifecycle(this._injected);

  @override
  ConfigDatabase get configDatabase => _injected;
}

void main() {
  late MockDatabaseHelper mockDb;
  late ConfigDatabase configDb;

  setUpAll(() {
    installFakePathProvider();
    installTestLogger();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    mockDb = MockDatabaseHelper();
    await mockDb.setup();
    configDb = ConfigDatabase(
      queryExecutor: NativeDatabase.memory(),
      setupOnInit: true,
    );
    await configDb.setup();

    await GetIt.I.reset();
    GetIt.I
      ..registerSingleton<Signal<AppDatabaseLifecycle>>(
        signal(_MockAppDatabaseLifecycle(mockDb.database)),
      )
      ..registerSingleton<Signal<ConfigDatabaseLifecycle>>(
        signal(_MockConfigDatabaseLifecycle(configDb)),
      )
      ..registerLazySingleton<ConfigService>(ConfigService.new)
      ..registerLazySingleton<ThemeManager>(() => ThemeManager(configDb))
      ..registerLazySingleton<ImageCacheManager>(ImageCacheManager.new)
      ..registerLazySingleton<SettingsCoordinator>(() => SettingsCoordinator(
            configService: GetIt.I.get<ConfigService>(),
            dataService: DataSettingsService(),
            themeApplier: ThemeNotifier(),
            optionsStore: ThemeOptionsStore(),
          ));
  });

  tearDown(() async {
    await mockDb.dispose();
    await configDb.close();
    await GetIt.I.reset();
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(1600, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: RootPage()));
    await settle(tester);
  }

  /// Closes the app and lets its database streams finish.
  Future<void> closeApp(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  }

  /// The text field that has the focus.
  TextEditingController focused(WidgetTester tester) => tester
      .widgetList<EditableText>(find.byType(EditableText))
      .singleWhere((field) => field.focusNode.hasFocus)
      .controller;

  final search = find.byType(SearchField);

  testWidgets("Ctrl+K goes to the search, ready to type over it",
      (tester) async {
    await pumpApp(tester);
    await tester.enterText(search, "old search");
    FocusManager.instance.primaryFocus!.unfocus();
    await settle(tester);

    await pressShortcut(tester, LogicalKeyboardKey.keyK);
    await tester.pump();

    expect(focused(tester).text, "old search");
    expect(focused(tester).selection,
        const TextSelection(baseOffset: 0, extentOffset: 10));
    await closeApp(tester);
  });

  testWidgets("Ctrl+N opens a new link, ready to type the URL", (tester) async {
    await pumpApp(tester);
    // Also while typing somewhere else.
    await tester.tap(search);
    await settle(tester);

    await pressShortcut(tester, LogicalKeyboardKey.keyN);
    await settle(tester);

    expect(find.byType(CreateLinkPage), findsOneWidget);
    tester.testTextInput.enterText("https://example.com");
    await tester.pump();
    final field = find.descendant(
      of: find.byKey(const Key("link_input_single_url_field")),
      matching: find.byType(EditableText),
    );
    expect(tester.widget<EditableText>(field).controller.text,
        "https://example.com");

    // Pressed again it must not throw away what was typed.
    await pressShortcut(tester, LogicalKeyboardKey.keyN);
    await settle(tester);
    expect(tester.widget<EditableText>(field).controller.text,
        "https://example.com");

    await tester.tap(find.byKey(const Key("create_link_close_button")));
    await settle(tester);
    expect(find.byType(CreateLinkPage), findsNothing);
    expect(search, findsOneWidget);
    await closeApp(tester);
  });

  testWidgets("Ctrl+N doesn't leave the settings, which may be unsaved",
      (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byTooltip("Settings"));
    await settle(tester);
    await pressShortcut(tester, LogicalKeyboardKey.keyN);
    await settle(tester);

    expect(find.byType(ConfigPage), findsOneWidget);
    await closeApp(tester);
  });

  testWidgets("a shortcut changed in the settings works on every page",
      (tester) async {
    addTearDown(() => chosenShortcutKeys.value = {});
    await pumpApp(tester);
    await tester.tap(find.byTooltip("Settings"));
    await settle(tester);
    await tester.tap(find.text("Shortcuts"));
    await settle(tester);
    await tester.tap(find.byKey(const Key("shortcut_keys_search")));
    await settle(tester);
    await pressShortcut(tester, LogicalKeyboardKey.keyL);
    await settle(tester);
    expect(find.text("Ctrl+L"), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey("settings-navigation-back")));
    await settle(tester);
    expect(find.text("Search across all items... (Ctrl+L)"), findsOneWidget);
    await pressShortcut(tester, LogicalKeyboardKey.keyK);
    await tester.pump();
    expect(tester.widget<SearchField>(search).focusNode!.hasFocus, isFalse);
    await pressShortcut(tester, LogicalKeyboardKey.keyL);
    await tester.pump();
    expect(tester.widget<SearchField>(search).focusNode!.hasFocus, isTrue);
    await closeApp(tester);
  });

  testWidgets(
      "the add dialog tells the shortcut and that documents can't "
      "be added", (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text("Add New"));
    await settle(tester);
    expect(find.text("Ctrl+N"), findsOneWidget);

    await tester.tap(find.text("Document"));
    await settle(tester);
    expect(find.text("Documents can't be added yet"), findsOneWidget);
    expect(search, findsOneWidget);
    await closeApp(tester);
  });
}
