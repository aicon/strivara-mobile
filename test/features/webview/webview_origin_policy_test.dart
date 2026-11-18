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
  });
}
