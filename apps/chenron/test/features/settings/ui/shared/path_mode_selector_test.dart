import "package:chenron/features/settings/ui/shared/path_mode_selector.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  final options = [
    PathModeOption(
      label: "Default",
      resolveSubtitle: () async => "/default",
    ),
    PathModeOption(
      label: "App data",
      resolveSubtitle: () async => "/data",
      resolveValue: () async => "/data",
    ),
    const PathModeOption(label: "Custom", isCustom: true),
  ];

  Future<List<String?>> pumpSelector(WidgetTester tester, String? path) async {
    final changes = <String?>[];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: PathModeSelector(
            currentPath: path,
            options: options,
            fieldLabel: "Cache Path",
            onPathChanged: changes.add,
            detectInitialMode: (path) async => path == "/data" ? 1 : 2,
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    return changes;
  }

  testWidgets("shows the path of the choice that is on", (tester) async {
    final changes = await pumpSelector(tester, null);
    expect(find.text("/default"), findsOneWidget);
    expect(find.text("/data"), findsNothing);

    await tester.tap(find.text("App data"));
    await tester.pumpAndSettle();
    expect(find.text("/default"), findsNothing);
    expect(find.text("/data"), findsOneWidget);
    expect(changes, ["/data"]);

    await tester.tap(find.text("Default"));
    await tester.pumpAndSettle();
    expect(changes, ["/data", null]);
  });

  testWidgets("takes a path of your own", (tester) async {
    final changes = await pumpSelector(tester, null);
    expect(find.byType(TextField), findsNothing);

    await tester.tap(find.text("Custom"));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), " /mine ");
    expect(changes.last, "/mine");
    expect(find.text("Browse"), findsOneWidget);
  });

  testWidgets("starts on the choice that is saved", (tester) async {
    await pumpSelector(tester, "/data");
    expect(find.text("/data"), findsOneWidget);
    expect(find.byType(TextField), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await pumpSelector(tester, "/mine");
    expect(find.widgetWithText(TextField, "/mine"), findsOneWidget);
  });
}
