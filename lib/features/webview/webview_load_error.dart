import 'package:flutter_inappwebview/flutter_inappwebview.dart';

/// Why the Strivara WebView main frame failed to load.
enum WebViewLoadErrorKind {
  /// Device has no usable network (airplane mode, DNS, connection lost).
  offline,

  /// Reachable network but the server/proxy failed (5xx / host errors).
  serverUnavailable,
}

/// Main-frame load failure shown as a native overlay (not chromewebdata).
class WebViewLoadError {
  const WebViewLoadError({
    required this.kind,
    this.failedUrl,
  });

  final WebViewLoadErrorKind kind;
  final Uri? failedUrl;
}

/// Whether a WebView resource callback should drive the full-page overlay.
bool isWebViewMainFrameFailure({required bool? isForMainFrame}) =>
    isForMainFrame == true;

/// Maps an HTTP status on the main document to an overlay kind, or `null`.
WebViewLoadErrorKind? webViewLoadErrorKindForHttpStatus(int? statusCode) {
  switch (statusCode) {
    case 502:
    case 503:
    case 504:
      return WebViewLoadErrorKind.serverUnavailable;
    default:
      return null;
  }
}

/// Maps a Chromium/resource error type to an overlay kind.
WebViewLoadErrorKind webViewLoadErrorKindForResourceError(
  WebResourceErrorType? type,
) {
  if (type == null) return WebViewLoadErrorKind.serverUnavailable;
  if (type == WebResourceErrorType.NOT_CONNECTED_TO_INTERNET ||
      type == WebResourceErrorType.NETWORK_CONNECTION_LOST ||
      type == WebResourceErrorType.HOST_LOOKUP ||
      type == WebResourceErrorType.CANNOT_CONNECT_TO_HOST ||
      type == WebResourceErrorType.CANNOT_LOAD_FROM_NETWORK ||
      type == WebResourceErrorType.TIMEOUT ||
      type == WebResourceErrorType.CONNECTION_ABORTED ||
      type == WebResourceErrorType.SERVER_UNREACHABLE ||
      type == WebResourceErrorType.DATA_NOT_ALLOWED ||
      type == WebResourceErrorType.INTERNATIONAL_ROAMING_OFF) {
    return WebViewLoadErrorKind.offline;
  }
  return WebViewLoadErrorKind.serverUnavailable;
}

/// Prefer the last good same-origin URL; otherwise the configured root.
Uri webViewRetryUrl({
  required Uri rootUrl,
  Uri? lastGoodUrl,
}) {
  final good = lastGoodUrl;
  if (good == null) return rootUrl;
  if (good.scheme != 'http' && good.scheme != 'https') return rootUrl;
  // Caller already keeps lastGoodUrl same-origin; still defend here.
  if (good.host.toLowerCase() != rootUrl.host.toLowerCase()) return rootUrl;
  return good;
}
