import "dart:async";
import "dart:convert";
import "dart:io";
import "dart:typed_data";

import "package:app_logger/app_logger.dart";
import "package:chenron/features/browser_extension/service/extension_api.dart";

/// Answers the browser extension on this computer.
///
/// Any website can send requests to a local port, so who is asking is checked
/// before anything else:
/// - the code from the settings page has to come with every request;
/// - requests from web pages are refused by their `Origin`. There are no CORS
///   headers either, so a page can't send the code or read an answer;
/// - the `Host` has to be this address, so that a site can't pass for it by
///   pointing its own name here (DNS rebinding).
class ExtensionServer {
  /// The extension looks here. Below 32768, where no system hands out ports
  /// for outgoing connections.
  static const int defaultPort = 27836;

  static const int _maxBodyBytes = 64 * 1024;
  static const Duration _bodyTimeout = Duration(seconds: 10);
  static const Set<String> _extensionSchemes = {
    "chrome-extension",
    "moz-extension",
  };

  final ExtensionApi _api;
  final int _port;

  HttpServer? _server;
  String _code = "";

  ExtensionServer(this._api, {int port = defaultPort}) : _port = port;

  /// The port in use, while running.
  int? get port => _server?.port;

  /// Starts answering whoever knows [code]. Throws a [SocketException] when
  /// the port is taken.
  Future<void> start({required String code}) async {
    _code = code;
    if (_server != null) return;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, _port);
    _server = server;
    server.listen(
      (request) => unawaited(_handle(request)),
      onError: (Object e, StackTrace s) =>
          loggerGlobal.warning("ExtensionServer", "Connection failed", e, s),
    );
    loggerGlobal.info("ExtensionServer", "Listening on port ${server.port}");
  }

  Future<void> stop() async {
    final server = _server;
    _server = null;
    await server?.close(force: true);
  }

  Future<void> _handle(HttpRequest request) async {
    try {
      final (status, body) = await _answer(request);
      request.response
        ..statusCode = status
        ..headers.contentType = ContentType.json
        ..write(jsonEncode(body));
      await request.response.close();
    } catch (e, s) {
      // The browser went away.
      loggerGlobal.fine("ExtensionServer", "Answer not sent", e, s);
    }
  }

  Future<(int, Map<String, Object?>)> _answer(HttpRequest request) async {
    final Uint8List? bytes;
    try {
      bytes = await _readBody(request);
    } on TimeoutException {
      return (HttpStatus.requestTimeout, _error("The request is incomplete."));
    }

    if (!_isFromExtension(request)) {
      return (HttpStatus.forbidden, _error("Not allowed."));
    }
    if (!_hasCode(request)) {
      return (HttpStatus.unauthorized, _error("Wrong connection code."));
    }
    if (request.method != "POST") {
      return (HttpStatus.methodNotAllowed, _error("Use POST."));
    }
    if (bytes == null) {
      return (
        HttpStatus.requestEntityTooLarge,
        _error("This is too long for Chenron to save."),
      );
    }

    try {
      switch (request.uri.path) {
        case "/v1/page":
          final body = _parse(bytes);
          return (
            HttpStatus.ok,
            await _api.describePage(
              url: _string(body, "url"),
              folderIds: _strings(body, "folderIds"),
            ),
          );
        case "/v1/links":
          final body = _parse(bytes);
          return (
            HttpStatus.ok,
            await _api.saveLink(
              url: _string(body, "url"),
              tags: _strings(body, "tags"),
              folderIds: _strings(body, "folderIds"),
            ),
          );
        default:
          return (HttpStatus.notFound, _error("Unknown request."));
      }
    } on ExtensionRequestException catch (e) {
      return (HttpStatus.unprocessableEntity, _error(e.message));
    } on FormatException catch (e) {
      return (HttpStatus.badRequest, _error("Bad request: ${e.message}"));
    } catch (e, s) {
      loggerGlobal.severe("ExtensionServer", "Request failed", e, s);
      return (
        HttpStatus.internalServerError,
        _error("Something went wrong in Chenron."),
      );
    }
  }

  bool _isFromExtension(HttpRequest request) {
    if (request.headers.value(HttpHeaders.hostHeader) != "127.0.0.1:$port") {
      return false;
    }
    // Browsers leave it out of some requests, but never of a page's POST.
    final origin = request.headers.value("origin");
    return origin == null ||
        _extensionSchemes.contains(Uri.tryParse(origin)?.scheme);
  }

  bool _hasCode(HttpRequest request) {
    final given = request.headers.value(HttpHeaders.authorizationHeader) ?? "";
    final expected = "Bearer $_code";
    // Takes equally long wherever the first difference is.
    var difference = given.length ^ expected.length;
    for (var i = 0; i < given.length && i < expected.length; i++) {
      difference |= given.codeUnitAt(i) ^ expected.codeUnitAt(i);
    }
    return _code.isNotEmpty && difference == 0;
  }

  /// The whole body, or null if it is too long to keep.
  ///
  /// It is read to the end even if the request is going to be refused.
  /// Otherwise the connection is closed right after the answer, which can get
  /// lost that way.
  Future<Uint8List?> _readBody(HttpRequest request) async {
    final bytes = BytesBuilder(copy: false);
    var length = 0;
    await for (final chunk in request.timeout(_bodyTimeout)) {
      length += chunk.length;
      if (length <= _maxBodyBytes) bytes.add(chunk);
    }
    return length <= _maxBodyBytes ? bytes.takeBytes() : null;
  }

  Map<String, dynamic> _parse(Uint8List bytes) {
    final body = jsonDecode(utf8.decode(bytes));
    if (body is! Map<String, dynamic>) {
      throw const FormatException("expected an object");
    }
    return body;
  }

  String _string(Map<String, dynamic> body, String key) => switch (body[key]) {
        final String value => value,
        _ => throw FormatException("$key is missing"),
      };

  Set<String> _strings(Map<String, dynamic> body, String key) =>
      switch (body[key]) {
        null => const {},
        final List<dynamic> values when values.every((v) => v is String) =>
          values.cast<String>().toSet(),
        _ => throw FormatException("$key must be a list of strings"),
      };

  Map<String, Object?> _error(String message) => {"error": message};
}
