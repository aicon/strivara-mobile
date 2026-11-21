import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:strivara/core/config/app_config.dart';
import 'package:strivara/core/services/diagnostics_service.dart';

/// AT_DOCUMENT_START script: expose `window.StrivaraNative` before Vue boot.
///
/// Delegates to `flutter_inappwebview.callHandler('StrivaraAuth', action)` so
/// the SPA `isMobileWebView()` check succeeds on the first frame.
String get strivaraNativeBridgeUserScript => '''
(function () {
  if (window.StrivaraNative) return;
  function call(action) {
    if (!window.flutter_inappwebview ||
        typeof window.flutter_inappwebview.callHandler !== 'function') {
      console.error('StrivaraAuth bridge unavailable for', action);
      return Promise.reject(new Error('StrivaraAuth bridge unavailable'));
    }
    console.log('StrivaraAuth call', action);
    return window.flutter_inappwebview.callHandler('StrivaraAuth', action)
      .then(function (result) {
        console.log('StrivaraAuth ok', action, typeof result);
        return result;
      })
      .catch(function (err) {
        console.error('StrivaraAuth fail', action, err && (err.message || err));
        throw err;
      });
  }
  window.StrivaraNative = {
    requestWebViewTicket: function () { return call('requestWebViewTicket'); },
    openNativeLogin: function () { return call('openNativeLogin'); },
    requestNativeLogout: function () { return call('requestNativeLogout'); }
  };
  console.log('StrivaraNative bridge installed');
})();
''';

/// WebView cookie / storage wipe for logout (no shared refresh sync).
///
/// Ticket dual-session: the SPA obtains its own web refresh cookie via
/// `webview-exchange`. Native never copies refresh cookies into CookieManager.
class WebViewSessionBridge {
  WebViewSessionBridge({
    required this.config,
    DiagnosticsService? diagnostics,
    CookieManager? cookieManager,
  }) : _diagnostics = diagnostics,
       _cookiesOverride = cookieManager;

  final AppConfig config;
  final DiagnosticsService? _diagnostics;
  final CookieManager? _cookiesOverride;

  /// Lazy so constructing AppServices in unit tests does not require a
  /// platform WebView implementation.
  CookieManager get _cookies =>
      _cookiesOverride ?? CookieManager.instance();

  /// Clears cookies, WebStorage, and cache for a full native logout wipe.
  Future<void> clearWebViewSession({String? origin}) async {
    try {
      await _cookies.deleteAllCookies();
    } catch (_) {}
    try {
      await WebStorageManager.instance().deleteAllData();
    } catch (_) {}
    try {
      await InAppWebViewController.clearAllCache();
    } catch (_) {}
    _diagnostics?.recordBreadcrumbSync(
      'webview.session.cleared',
      details: {'origin': origin},
    );
  }
}
