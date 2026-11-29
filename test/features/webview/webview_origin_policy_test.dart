import 'package:strivara/features/webview/webview_download_service.dart';
import 'package:strivara/features/webview/webview_origin_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('WebViewOriginPolicy', () {
    final policy = WebViewOriginPolicy(
      WebViewOriginPolicy.rootUriFromServerUrl('https://strivara.example'),
    );

    test('same origin stays in WebView', () {
      expect(
        policy.decide(Uri.parse('https://strivara.example/activities')),
        WebViewNavigationDecision.allowInWebView,
      );
    });

    test('other https opens external', () {
      expect(
        policy.decide(Uri.parse('https://maps.example/path')),
        WebViewNavigationDecision.openExternal,
      );
    });

    test('mailto opens external', () {
      expect(
        policy.decide(Uri.parse('mailto:user@example.com')),
        WebViewNavigationDecision.openExternal,
      );
    });

    test('rootUriFromServerUrl strips path', () {
      final root = WebViewOriginPolicy.rootUriFromServerUrl(
        'https://strivara.example/api/v1',
      );
      expect(root.toString(), 'https://strivara.example/');
    });

    test('about:blank stays in WebView', () {
      expect(
        policy.decide(Uri.parse('about:blank')),
        WebViewNavigationDecision.allowInWebView,
      );
    });

    test('data URLs are blocked', () {
      expect(
        policy.decide(Uri.parse('data:text/html,hi')),
        WebViewNavigationDecision.block,
      );
    });

    test('downloads stay on the configured server', () {
      expect(
        policy.allowsHttpDownload(
          Uri.parse('https://strivara.example/api/v1/activities/1/download'),
        ),
        isTrue,
      );
      expect(
        policy.allowsHttpDownload(Uri.parse('https://files.example/a.gpx')),
        isFalse,
      );
      expect(
        policy.allowsHttpDownload(Uri.parse('data:text/plain,hi')),
        isFalse,
      );
    });

    test('bridge trust rejects data and late about:blank', () {
      final root = WebViewOriginPolicy.rootUriFromServerUrl(
        'https://strivara.example',
      );
      expect(
        WebViewOriginPolicy.trustedForBridge(
          liveUrl: Uri.parse('about:blank'),
          expected: root,
          configuredRoot: root,
          documentCommitted: false,
        ),
        isTrue,
      );
      expect(
        WebViewOriginPolicy.trustedForBridge(
          liveUrl: Uri.parse('about:blank'),
          expected: root,
          configuredRoot: root,
          documentCommitted: true,
        ),
        isFalse,
      );
      expect(
        WebViewOriginPolicy.trustedForBridge(
          liveUrl: Uri.parse('data:text/html,x'),
          expected: root,
          configuredRoot: root,
          documentCommitted: false,
        ),
        isFalse,
      );
      expect(
        WebViewOriginPolicy.trustedForBridge(
          liveUrl: Uri.parse('https://strivara.example/app'),
          expected: root,
          configuredRoot: root,
          documentCommitted: true,
        ),
        isTrue,
      );
    });
  });

  test('enqueueHttp refuses a foreign origin before native download', () {
    final service = WebViewDownloadService();
    expect(
      () => service.enqueueHttp(
        url: 'https://files.example/a.gpx',
        allowedOrigin: Uri.parse('https://strivara.example/'),
      ),
      throwsA(isA<StateError>()),
    );
  });
}
