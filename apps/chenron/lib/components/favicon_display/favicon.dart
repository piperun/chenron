import "dart:async";
import "dart:collection";

import "package:app_logger/app_logger.dart";
import "package:favicon/favicon.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter_svg/flutter_svg.dart";

class Favicon extends StatelessWidget {
  final String url;

  /// LRU-bounded resolved-URL cache. Evicts oldest entries past [_maxCacheSize]
  /// to prevent unbounded growth across long sessions.
  static const int _maxCacheSize = 500;
  static final LinkedHashMap<String, Future<String?>> _cache = LinkedHashMap();
  @visibleForTesting
  static Future<String?> Function(String url)? debugResolver;

  factory Favicon({Key? key, required String url}) {
    return Favicon._internal(key: key, url: url);
  }

  const Favicon._internal({super.key, required this.url});

  static Future<String?> _getFavIconUrl(String url) {
    final existing = _cache.remove(url);
    if (existing != null) {
      _cache[url] = existing;
      return existing;
    }

    final resolver = debugResolver;
    final pending = (resolver == null
            ? FaviconFinder.getBest(url).then((favicon) => favicon?.url)
            : resolver(url))
        .catchError((Object error) {
      // Log the error once and cache the null result
      loggerGlobal.warning("FavIcon", "Error while fetching favicon: $error");
      return null;
    });

    _putInCache(url, pending);
    return pending;
  }

  static void _putInCache(String url, Future<String?> future) {
    if (_cache.length >= _maxCacheSize) {
      final evicted = _cache.remove(_cache.keys.first);
      if (evicted != null) unawaited(evicted);
    }
    _cache[url] = future;
  }

  @visibleForTesting
  static int get debugCacheSize => _cache.length;

  @visibleForTesting
  static int get debugMaxCacheSize => _maxCacheSize;

  @visibleForTesting
  static void debugClearCache() => _cache.clear();

  @visibleForTesting
  static void debugPutInCache(String url, Future<String?> future) =>
      _putInCache(url, future);

  @visibleForTesting
  static bool debugContains(String url) => _cache.containsKey(url);

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String?>(
      future: _getFavIconUrl(url),
      builder: (context, snapshot) {
        if (snapshot.hasData && snapshot.data != null) {
          if (snapshot.data!.endsWith("svg")) {
            return SvgPicture.network(
              snapshot.data!,
              width: 16,
              height: 16,
              placeholderBuilder: (context) => const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              errorBuilder: (context, error, stackTrace) {
                // Silently handle SVG parsing errors
                // This catches errors but they still get logged by the SVG parser
                return const Icon(Icons.link, size: 16);
              },
            );
          } else {
            return Image.network(
              snapshot.data!,
              width: 16,
              height: 16,
              // Decode at the 16px display size (2x for DPR) instead of the
              // source resolution — favicons are commonly 256px PNGs, and one
              // is rendered per link cell.
              cacheWidth: 32,
              cacheHeight: 32,
              errorBuilder: (context, error, stackTrace) {
                return const Icon(Icons.link, size: 16);
              },
            );
          }
        }
        if (snapshot.hasError) {
          // Error already logged and cached in _getFavIconUrl
          return const Icon(Icons.link, size: 16);
        }
        if (snapshot.connectionState != ConnectionState.done) {
          return const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          );
        } else {
          return const Icon(Icons.link, size: 16);
        }
      },
    );
  }
}
