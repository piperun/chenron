import "dart:io";

import "package:chenron/features/browser_extension/service/extension_access.dart";
import "package:chenron/features/browser_extension/service/extension_api.dart";
import "package:chenron/features/browser_extension/service/extension_server.dart";
import "package:chenron/features/browser_extension/ui/browser_extension_settings.dart";
import "package:chenron_mockups/chenron_mockups.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:get_it/get_it.dart";
import "package:shared_preferences/shared_preferences.dart";

/// Doesn't open a port.
class _FakeServer extends ExtensionServer {
  String? code;
  bool isPortTaken = false;

  _FakeServer() : super(ExtensionApi());

  @override
  Future<void> start({required String code}) async {
    if (isPortTaken) throw const SocketException("in use");
    this.code = code;
  }

  @override
  Future<void> stop() async => code = null;
}

void main() {
  late _FakeServer server;
  late ExtensionAccess access;

  setUpAll(installTestLogger);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    server = _FakeServer();
    access = ExtensionAccess(server);
    await GetIt.I.reset();
    GetIt.I.registerSingleton<ExtensionAccess>(access);
  });

  tearDown(GetIt.I.reset);

  Future<void> pumpPage(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: BrowserExtensionSettings()),
    ));
    await tester.pumpAndSettle();
  }

  final toggle = find.byKey(const Key("browser_extension_switch"));
  final codeText = find.byKey(const Key("browser_extension_code"));

  group("access", () {
    test("is off until it is turned on", () async {
      await access.restore();
      expect(access.state.value.isEnabled, isFalse);
      expect(server.code, isNull);
    });

    test("comes back after a restart with the same code", () async {
      await access.enable();
      final code = access.state.value.code!;
      expect(code.length, greaterThanOrEqualTo(32));

      final nextServer = _FakeServer();
      final next = ExtensionAccess(nextServer);
      await next.restore();
      expect(next.state.value.code, code);
      expect(nextServer.code, code);

      await next.disable();
      final last = ExtensionAccess(_FakeServer());
      await last.restore();
      expect(last.state.value.isEnabled, isFalse);
    });
  });

  testWidgets("turning it on shows the code to copy", (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == "Clipboard.setData") {
        copied = (call.arguments as Map<Object?, Object?>)["text"] as String?;
      }
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));

    await pumpPage(tester);
    expect(codeText, findsNothing);

    await tester.tap(toggle);
    await tester.pumpAndSettle();
    final code = tester.widget<SelectableText>(codeText).data;
    expect(code, server.code);
    await tester.tap(find.byKey(const Key("browser_extension_copy")));
    await tester.pumpAndSettle();
    expect(copied, code);

    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(codeText, findsNothing);
    expect(server.code, isNull);
  });

  testWidgets("a new code needs a confirmation", (tester) async {
    await access.enable();
    final old = server.code;
    await pumpPage(tester);

    await tester.tap(find.text("New code"));
    await tester.pumpAndSettle();
    await tester.tap(find.text("Cancel"));
    await tester.pumpAndSettle();
    expect(server.code, old);

    await tester.tap(find.text("New code"));
    await tester.pumpAndSettle();
    await tester.tap(find.text("Make new code"));
    await tester.pumpAndSettle();
    expect(server.code, isNot(old));
    expect(tester.widget<SelectableText>(codeText).data, server.code);
  });

  testWidgets("a taken port is explained and can be tried again",
      (tester) async {
    server.isPortTaken = true;
    await pumpPage(tester);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(find.textContaining("is not available"), findsOneWidget);
    expect(codeText, findsNothing);

    server.isPortTaken = false;
    await tester.tap(find.text("Try again"));
    await tester.pumpAndSettle();
    expect(find.textContaining("is not available"), findsNothing);
    expect(codeText, findsOneWidget);
  });
}
