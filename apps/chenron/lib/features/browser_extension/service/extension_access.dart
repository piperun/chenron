import "dart:convert";
import "dart:io";
import "dart:math";

import "package:app_logger/app_logger.dart";
import "package:chenron/features/browser_extension/service/extension_server.dart";
import "package:flutter/foundation.dart";
import "package:shared_preferences/shared_preferences.dart";
import "package:signals/signals.dart";

/// Whether the browser extension can connect.
@immutable
class ExtensionAccessState {
  final bool isEnabled;

  /// What the user copies into the extension to connect it.
  final String? code;

  /// Why the extension can't connect although it is allowed to.
  final String? error;

  const ExtensionAccessState({
    required this.isEnabled,
    this.code,
    this.error,
  });

  static const off = ExtensionAccessState(isEnabled: false);
}

/// Lets the browser extension in, or not. Off until the user turns it on.
///
/// Changes apply at once, and are remembered for the next start.
class ExtensionAccess {
  static const _enabledKey = "browser_extension_enabled";
  static const _codeKey = "browser_extension_code";

  final ExtensionServer _server;
  final Signal<ExtensionAccessState> _state = signal(ExtensionAccessState.off);

  ExtensionAccess(this._server);

  ReadonlySignal<ExtensionAccessState> get state => _state;

  /// Restores what the user chose before.
  Future<void> restore() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_enabledKey) ?? false) await enable();
  }

  /// Keeps the code from last time, so that connected browsers stay connected.
  Future<void> enable() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledKey, true);
    await _start(prefs.getString(_codeKey) ?? await _createCode(prefs));
  }

  Future<void> disable() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledKey, false);
    await _server.stop();
    _state.value = ExtensionAccessState.off;
  }

  /// Disconnects every browser until it gets the new code.
  Future<void> renewCode() async {
    await _start(await _createCode(await SharedPreferences.getInstance()));
  }

  Future<void> dispose() async {
    await _server.stop();
    _state.dispose();
  }

  Future<void> _start(String code) async {
    String? error;
    try {
      await _server.start(code: code);
    } on SocketException catch (e, s) {
      loggerGlobal.warning("ExtensionAccess", "Couldn't start", e, s);
      error = "Port ${ExtensionServer.defaultPort} is not available. Another "
          "program is using it, or a second Chenron is open.";
    }
    _state.value =
        ExtensionAccessState(isEnabled: true, code: code, error: error);
  }

  Future<String> _createCode(SharedPreferences prefs) async {
    final random = Random.secure();
    final code =
        base64UrlEncode([for (var i = 0; i < 24; i++) random.nextInt(256)]);
    await prefs.setString(_codeKey, code);
    return code;
  }
}
