import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strivara/features/webview/webview_load_error.dart';
import 'package:strivara/features/webview/webview_load_error_overlay.dart';
import 'package:strivara/l10n/app_localizations.dart';
import 'package:strivara/shared/adaptive/adaptive.dart';

void main() {
  group('webview load error helpers', () {
    test('only main-frame failures drive the overlay', () {
      expect(isWebViewMainFrameFailure(isForMainFrame: true), isTrue);
      expect(isWebViewMainFrameFailure(isForMainFrame: false), isFalse);
      expect(isWebViewMainFrameFailure(isForMainFrame: null), isFalse);
    });

    test('HTTP 502/503/504 map to serverUnavailable', () {
      expect(
        webViewLoadErrorKindForHttpStatus(503),
        WebViewLoadErrorKind.serverUnavailable,
      );
      expect(webViewLoadErrorKindForHttpStatus(404), isNull);
      expect(webViewLoadErrorKindForHttpStatus(200), isNull);
    });

    test('resource types distinguish offline vs server', () {
      expect(
        webViewLoadErrorKindForResourceError(
          WebResourceErrorType.NOT_CONNECTED_TO_INTERNET,
        ),
        WebViewLoadErrorKind.offline,
      );
      expect(
        webViewLoadErrorKindForResourceError(
          WebResourceErrorType.HOST_LOOKUP,
        ),
        WebViewLoadErrorKind.offline,
      );
      expect(
        webViewLoadErrorKindForResourceError(
          WebResourceErrorType.FAILED_SSL_HANDSHAKE,
        ),
        WebViewLoadErrorKind.serverUnavailable,
      );
    });

    test('retry URL prefers last good same-host URL', () {
      final root = Uri.parse('https://strivara.example/');
      final good = Uri.parse('https://strivara.example/activities');
      expect(
        webViewRetryUrl(rootUrl: root, lastGoodUrl: good),
        good,
      );
      expect(
        webViewRetryUrl(
          rootUrl: root,
          lastGoodUrl: Uri.parse('https://evil.example/'),
        ),
        root,
      );
      expect(webViewRetryUrl(rootUrl: root, lastGoodUrl: null), root);
    });
  });

  group('WebViewLoadErrorOverlay', () {
    testWidgets('shows offline copy and retry button', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        AdaptiveApp(
          title: 't',
          locale: const Locale('en'),
          home: WebViewLoadErrorOverlay(
            error: const WebViewLoadError(kind: WebViewLoadErrorKind.offline),
            onRetry: () => taps++,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final l10n = lookupAppLocalizations(const Locale('en'));
      expect(find.text(l10n.webViewOfflineMessage), findsOneWidget);
      expect(find.text(l10n.webViewRetry), findsOneWidget);

      await tester.tap(find.text(l10n.webViewRetry));
      expect(taps, 1);
    });

    testWidgets('retrying state hides the button', (tester) async {
      await tester.pumpWidget(
        const AdaptiveApp(
          title: 't',
          locale: Locale('en'),
          home: WebViewLoadErrorOverlay(
            error: WebViewLoadError(
              kind: WebViewLoadErrorKind.serverUnavailable,
            ),
            retrying: true,
            onRetry: _noop,
          ),
        ),
      );
      await tester.pump();

      final l10n = lookupAppLocalizations(const Locale('en'));
      expect(find.text(l10n.webViewRetry), findsNothing);
      expect(find.byType(AdaptiveLoadingIndicator), findsOneWidget);
    });
  });
}

void _noop() {}
