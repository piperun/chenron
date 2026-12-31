import "package:chenron/features/settings/coordinator/settings_coordinator.dart";
import "package:chenron/features/settings/service/config_service.dart";
import "package:chenron/features/settings/service/data_settings_service.dart";
import "package:chenron/features/settings/ui/archive/archive_settings.dart";
import "package:chenron/features/settings/ui/shared/switch_row.dart";
import "package:chenron/features/theme/state/theme_notifier.dart";
import "package:chenron/features/theme/state/theme_options_store.dart";
import "package:chenron_mockups/chenron_mockups.dart";
import "package:database/database.dart";
import "package:drift/native.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter_test/flutter_test.dart";
import "package:get_it/get_it.dart";
import "package:signals/signals.dart";

class _MockConfigDatabaseLifecycle extends ConfigDatabaseLifecycle {
  final ConfigDatabase _injected;

  _MockConfigDatabaseLifecycle(this._injected);

  @override
  ConfigDatabase get configDatabase => _injected;
}

void main() {
  late SettingsCoordinator coordinator;

  setUpAll(() {
    installFakePathProvider();
    installTestLogger();
  });

  setUp(() async {
    await GetIt.I.reset();
    final configDb = ConfigDatabase(queryExecutor: NativeDatabase.memory());
    addTearDown(configDb.close);
    GetIt.I.registerSingleton<Signal<ConfigDatabaseLifecycle>>(
      signal(_MockConfigDatabaseLifecycle(configDb)),
    );
    coordinator = SettingsCoordinator(
      configService: ConfigService(),
      dataService: DataSettingsService(),
      themeApplier: ThemeNotifier(),
      optionsStore: ThemeOptionsStore(),
    );
    GetIt.I.registerSingleton<SettingsCoordinator>(coordinator);
  });

  tearDown(GetIt.I.reset);

  Future<void> pumpPanel(WidgetTester tester) => tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: ArchiveSettingsPanel()),
          ),
        ),
      );

  Switch switchOf(WidgetTester tester, String service) =>
      tester.widget<Switch>(find.descendant(
        of: find.widgetWithText(SwitchRow, "Archive to $service by Default"),
        matching: find.byType(Switch),
      ));

  testWidgets("archive.org needs keys", (tester) async {
    coordinator.archive.update((s) => s.copyWith(defaultArchiveOrg: true));
    await pumpPanel(tester);
    expect(switchOf(tester, "archive.org").value, isFalse);
    expect(switchOf(tester, "archive.org").onChanged, isNull);

    coordinator.archive.update((s) => s.copyWith(
        archiveOrgS3AccessKey: "access", archiveOrgS3SecretKey: "secret"));
    await tester.pump();
    expect(switchOf(tester, "archive.org").value, isTrue);

    await tester.tap(find.text("Archive to archive.org by Default"));
    await tester.pump();
    expect(coordinator.archive.current.value.defaultArchiveOrg, isFalse);
  });

  testWidgets("archive.is can't be switched on, as nothing uses it",
      (tester) async {
    coordinator.archive.update((s) => s.copyWith(defaultArchiveIs: true));
    await pumpPanel(tester);

    expect(switchOf(tester, "archive.is").value, isFalse);
    expect(switchOf(tester, "archive.is").onChanged, isNull);
    expect(find.text("Not available yet."), findsOneWidget);
  });

  testWidgets("the key fields have names", (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpPanel(tester);

    expect(
      find.semantics.byPredicate((node) =>
          node.flagsCollection.isTextField &&
          node.label.contains("S3 Secret Key")),
      findsOne,
    );
    semantics.dispose();
  });
}
