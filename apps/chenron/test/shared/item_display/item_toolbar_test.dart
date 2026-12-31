import "package:chenron/features/settings/coordinator/settings_coordinator.dart";
import "package:chenron/features/theme/state/theme_options_store.dart";
import "package:chenron/locator.dart";
import "package:chenron/shared/item_display/item_toolbar.dart";
import "package:chenron/shared/item_display/widgets/display_mode/display_mode.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:shared_preferences/shared_preferences.dart";

import "../../features/viewer/viewer_test.mocks.dart";

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await locator.reset();
    locator.registerSingleton<SettingsCoordinator>(SettingsCoordinator(
      configService: MockConfigService(),
      dataService: MockDataSettingsService(),
      themeApplier: MockThemeNotifier(),
      optionsStore: ThemeOptionsStore(),
    ));
  });

  tearDown(locator.reset);

  for (final (width, hasSearch) in [
    (744.0, false), // Next to the sidebar in a window of 1024.
    (1024.0, true),
    (1600.0, true),
    (420.0, true),
  ]) {
    testWidgets("everything can be reached in a width of $width",
        (tester) async {
      tester.view
        ..physicalSize = Size(width, 700)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final filter = SearchFilter()..setup();
      addTearDown(filter.dispose);
      final chosen = <ViewMode>[];

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: ItemToolbar(
              searchFilter: filter,
              selectedTypes: const {},
              onFilterChanged: (_) {},
              sortMode: SortMode.nameAsc,
              onSortChanged: (_) {},
              viewMode: ViewMode.grid,
              onViewModeChanged: chosen.add,
              displayMode: DisplayMode.standard,
              onDisplayModeChanged: (_) {},
              showSearch: hasSearch,
              onTagFilterPressed: () {},
              onDeleteModeToggled: () {},
            ),
          ),
        ),
      ));

      expect(tester.takeException(), isNull);
      await tester.tap(find.byIcon(Icons.list));
      expect(chosen, [ViewMode.list]);
    });
  }
}
