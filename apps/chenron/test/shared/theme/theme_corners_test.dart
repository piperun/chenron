import "package:chenron/shared/item_display/widgets/toolbar/toolbar_button_style.dart";
import "package:chenron/shared/theme/theme_corners.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter_test/flutter_test.dart";
import "package:vibe/vibe.dart";

void main() {
  Future<BuildContext> pumpWith(WidgetTester tester, ThemeData theme) async {
    late BuildContext captured;
    await tester.pumpWidget(MaterialApp(
      theme: theme,
      home: Builder(builder: (context) {
        captured = context;
        return const SizedBox.shrink();
      }),
    ));
    return captured;
  }

  group("ThemeCorners", () {
    testWidgets("are square in a square theme", (tester) async {
      final context = await pumpWith(tester, NierTheme().build().light);

      expect(context.cardRadius, BorderRadius.zero);
      expect(context.buttonRadius, BorderRadius.zero);
      expect(context.inputRadius, BorderRadius.zero);
      expect(context.dialogRadius, BorderRadius.zero);
      expect(context.dialogTopRadius, BorderRadius.zero);
      expect(context.barRadius, BorderRadius.zero);
    });

    testWidgets("use Material's roundness in other themes", (tester) async {
      final context = await pumpWith(tester, ThemeData());
      const material = ShapeTokens.material;

      expect(context.cardRadius, BorderRadius.circular(material.cardCorner));
      expect(
        context.buttonRadius,
        BorderRadius.circular(material.buttonCorner),
      );
      expect(context.inputRadius, BorderRadius.circular(material.inputCorner));
      expect(
        context.dialogTopRadius,
        BorderRadius.vertical(top: Radius.circular(material.dialogCorner)),
      );
    });
  });

  group("toolbarButtonStyle", () {
    testWidgets("leaves the text colour to a theme that has one",
        (tester) async {
      final context = await pumpWith(tester, NierTheme().build().light);

      expect(toolbarButtonStyle(context).foregroundColor, isNull);
      expect(
        toolbarButtonStyle(context, highlight: Colors.red).foregroundColor,
        isNull,
      );
    });

    testWidgets("is muted otherwise, and coloured when switched on",
        (tester) async {
      final context = await pumpWith(tester, ThemeData());
      Color? textColor(ButtonStyle style) =>
          style.foregroundColor?.resolve(const <WidgetState>{});

      expect(
        textColor(toolbarButtonStyle(context)),
        Theme.of(context).colorScheme.onSurfaceVariant,
      );
      expect(
        textColor(toolbarButtonStyle(context, highlight: Colors.red)),
        Colors.red,
      );
    });
  });
}
