import 'package:strivara/features/webview/webview_origin_policy.dart';
import 'package:flutter/services.dart';

/// Native download helper for the Strivara WebView tab.
///
/// Channel: `strivara/webview_downloads`
/// - [enqueueHttp] — DownloadManager with cookies
/// - [saveBytes] — MediaStore / Downloads for blob payloads
class WebViewDownloadService {
  WebViewDownloadService({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel(_channelName);

  static const _channelName = 'strivara/webview_downloads';

  final MethodChannel _channel;

  Future<String> enqueueHttp({
    required String url,
    required Uri allowedOrigin,
    String? userAgent,
    String? contentDisposition,
    String? mimeType,
  }) async {
    final parsed = Uri.tryParse(url);
    if (parsed == null ||
        !WebViewOriginPolicy(allowedOrigin).allowsHttpDownload(parsed)) {
      throw StateError('Download URL is outside the configured server origin');
    }
    final name = await _channel.invokeMethod<String>('enqueueHttp', {
      'url': url,
      'allowedOrigin': allowedOrigin.toString(),
      'userAgent': userAgent,
      'contentDisposition': contentDisposition,
      'mimeType': mimeType,
    });
    return name ?? 'download';
  }

  Future<String> saveBytes({
    required String filename,
    required String base64,
    String? mimeType,
  }) async {
    final name = await _channel.invokeMethod<String>('saveBytes', {
      'filename': filename,
      'base64': base64,
      'mimeType': mimeType,
    });
    return name ?? filename;
  }
}
