/// Same-origin policy for the Strivara home WebView.
///
/// Internal navigation stays inside the configured server origin
/// (scheme + host + port). Other http(s) URLs open in the system browser.
/// Non-http schemes are left to the platform (mailto, tel, …) or blocked.
enum WebViewNavigationDecision {
  allowInWebView,
  openExternal,
  block,
}

class WebViewOriginPolicy {
  const WebViewOriginPolicy(this.allowedOrigin);

  /// Normalized server origin, e.g. `https://strivara.example` (no path).
  final Uri allowedOrigin;

  static Uri rootUriFromServerUrl(String serverUrl) {
    final uri = Uri.parse(serverUrl.trim());
    return Uri(
      scheme: uri.scheme,
      host: uri.host,
      port: uri.hasPort ? uri.port : null,
    ).replace(path: '/');
  }

  static bool sameOrigin(Uri a, Uri b) {
    if (a.scheme.toLowerCase() != b.scheme.toLowerCase()) return false;
    if (a.host.toLowerCase() != b.host.toLowerCase()) return false;
    return _effectivePort(a) == _effectivePort(b);
  }

  static int _effectivePort(Uri uri) {
    if (uri.hasPort) return uri.port;
    if (uri.isScheme('https')) return 443;
    if (uri.isScheme('http')) return 80;
    return uri.port;
  }

  /// HTTP(S) download that stays on the configured server.
  ///
  /// Activity-file downloads are served by that same origin. There is no
  /// server path that hands the WebView a foreign file URL.
  bool allowsHttpDownload(Uri request) {
    final scheme = request.scheme.toLowerCase();
    if (scheme != 'http' && scheme != 'https') return false;
    return sameOrigin(request, allowedOrigin);
  }

  /// Whether a JavaScript bridge call may run for [liveUrl].
  ///
  /// `data:` is never trusted. `about:blank` (or a missing URL) is trusted
  /// only before the first committed http(s) document, and only as the
  /// configured root. After that document commits, a blank URL is rejected.
  static bool trustedForBridge({
    required Uri? liveUrl,
    required Uri expected,
    required Uri configuredRoot,
    required bool documentCommitted,
  }) {
    final scheme = liveUrl?.scheme.toLowerCase();
    if (scheme == 'data') return false;
    if (liveUrl == null || scheme == null || scheme.isEmpty || scheme == 'about') {
      if (documentCommitted) return false;
      return sameOrigin(configuredRoot, expected);
    }
    if (scheme != 'http' && scheme != 'https') return false;
    return sameOrigin(liveUrl, expected);
  }

  WebViewNavigationDecision decide(Uri request) {
    final scheme = request.scheme.toLowerCase();
    if (scheme == 'http' || scheme == 'https') {
      if (sameOrigin(request, allowedOrigin)) {
        return WebViewNavigationDecision.allowInWebView;
      }
      return WebViewNavigationDecision.openExternal;
    }
    // about:blank is the initial document. data: documents are never loaded:
    // they would inherit the native ticket bridge.
    if (scheme == 'about') {
      return WebViewNavigationDecision.allowInWebView;
    }
    if (scheme == 'data') {
      return WebViewNavigationDecision.block;
    }
    // Custom schemes (mailto, tel, strivara-mobile, …): try external.
    if (scheme.isNotEmpty) {
      return WebViewNavigationDecision.openExternal;
    }
    return WebViewNavigationDecision.block;
  }
}
