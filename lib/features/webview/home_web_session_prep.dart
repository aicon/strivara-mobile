import 'package:strivara/features/webview/webview_session_bridge.dart';

/// Prepares WebView session data for the home tab without blocking forever.
///
/// Bootstrap does a network refresh + CookieManager writes. Either can hang on
/// a bad network or before a WebView exists — the home spinner must not wait
/// indefinitely. On timeout/failure we still sync the refresh cookie so the
/// SPA can restore via cookie when possible.
class HomeWebSessionPrep {
  const HomeWebSessionPrep._();

  /// Default ceiling for bootstrap before the home WebView must appear.
  static const Duration defaultTimeout = Duration(seconds: 5);

  static Future<NativeWebBootstrap?> prepare({
    required Future<NativeWebBootstrap?> Function() bootstrap,
    required Future<void> Function() syncCookies,
    Duration timeout = defaultTimeout,
  }) async {
    try {
      return await bootstrap().timeout(timeout);
    } catch (_) {
      try {
        await syncCookies().timeout(const Duration(seconds: 2));
      } catch (_) {
        // Cookie sync is best-effort; WebView still opens with the server URL.
      }
      return null;
    }
  }
}
