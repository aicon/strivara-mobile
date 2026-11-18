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

  WebViewNavigationDecision decide(Uri request) {
    final scheme = request.scheme.toLowerCase();
    if (scheme == 'http' || scheme == 'https') {
      if (sameOrigin(request, allowedOrigin)) {
        return WebViewNavigationDecision.allowInWebView;
      }
      return WebViewNavigationDecision.openExternal;
    }
    // about:blank and similar stay inside.
    if (scheme == 'about' || scheme == 'data') {
      return WebViewNavigationDecision.allowInWebView;
    }
    // Custom schemes (mailto, tel, strivara-mobile, …): try external.
    if (scheme.isNotEmpty) {
      return WebViewNavigationDecision.openExternal;
    }
    return WebViewNavigationDecision.block;
  }
}
