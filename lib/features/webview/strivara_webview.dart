import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:material_ui/material_ui.dart';
import 'package:strivara/core/services/app_scope.dart';
import 'package:strivara/core/services/platform/url_launcher_service.dart';
import 'package:strivara/core/theme/app_theme_tokens.dart';
import 'package:strivara/core/theme/brand_colors.dart';
import 'package:strivara/features/webview/webview_blob_download_script.dart';
import 'package:strivara/features/webview/webview_download_service.dart';
import 'package:strivara/features/webview/webview_mobile_chrome_script.dart';
import 'package:strivara/features/webview/webview_origin_policy.dart';
import 'package:strivara/features/webview/webview_session_bridge.dart';

/// Embedded Strivara server UI.
///
/// Behaviour (FitBridge `ServerWebView` port):
/// - JavaScript + DOM storage on; cookies kept across root reloads
/// - Cold start loads the configured origin root once; pull-to-refresh reloads
/// - Same-origin navigations stay inside; other http(s) → system browser
/// - Back uses WebView history first
/// - File chooser via plugin; HTTP + blob downloads via [WebViewDownloadService]
/// - Mobile chrome: hide web brand header; flush web bottom nav to native tabs
/// - Optional [sessionBootstrap] injects native web tokens before SPA boot
class StrivaraWebView extends StatefulWidget {
  const StrivaraWebView({
    super.key,
    required this.rootUrl,
    this.sessionBootstrap,
    this.downloadService,
    this.urlLauncher = const UrlLauncherService(),
    this.onCanGoBackChanged,
  });

  final Uri rootUrl;
  /// Tokens from [WebViewSessionBridge.bootstrapWebSession] (single login).
  final NativeWebBootstrap? sessionBootstrap;
  final WebViewDownloadService? downloadService;
  final UrlLauncherService urlLauncher;
  final ValueChanged<bool>? onCanGoBackChanged;

  @override
  StrivaraWebViewState createState() => StrivaraWebViewState();
}

class StrivaraWebViewState extends State<StrivaraWebView> {
  InAppWebViewController? _controller;
  PullToRefreshController? _pullToRefreshController;
  late WebViewOriginPolicy _policy;
  late final WebViewDownloadService _downloads;
  var _progress = 0;
  var _showProgress = false;
  var _clearHistoryOnNextPage = true;
  var _canGoBack = false;
  final _blobBuffers = <String, _BlobIncoming>{};

  UnmodifiableListView<UserScript> get _userScripts {
    final scripts = <UserScript>[
      UserScript(
        source: webViewMobileChromeScript,
        injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
      ),
    ];
    final boot = widget.sessionBootstrap;
    if (boot != null) {
      scripts.add(
        UserScript(
          source: boot.toUserScriptSource(),
          injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
        ),
      );
    }
    return UnmodifiableListView(scripts);
  }

  @override
  void initState() {
    super.initState();
    _policy = WebViewOriginPolicy(widget.rootUrl);
    _downloads = widget.downloadService ?? WebViewDownloadService();
    _pullToRefreshController = kIsWeb ||
            ![TargetPlatform.iOS, TargetPlatform.android]
                .contains(defaultTargetPlatform)
        ? null
        : PullToRefreshController(
            settings: PullToRefreshSettings(
              color: AppThemeTokens.brand,
            ),
            onRefresh: _onPullToRefresh,
          );
  }

  @override
  void didUpdateWidget(covariant StrivaraWebView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.rootUrl != widget.rootUrl) {
      _policy = WebViewOriginPolicy(widget.rootUrl);
      reloadRoot();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final brand = BrandColors.of(context).brand;
    _pullToRefreshController?.setColor(brand);
  }

  /// Loads the configured server root and clears history after the first paint
  /// so the hardware back button does not re-enter deep links from a prior tab
  /// visit. Cookies are intentionally preserved (no CookieManager wipe).
  Future<void> reloadRoot() async {
    final controller = _controller;
    if (controller == null) return;
    _clearHistoryOnNextPage = true;
    _setCanGoBack(false);
    await controller.loadUrl(
      urlRequest: URLRequest(url: WebUri.uri(widget.rootUrl)),
    );
  }

  Future<void> _onPullToRefresh() async {
    final controller = _controller;
    if (controller == null) {
      await _pullToRefreshController?.endRefreshing();
      return;
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      await controller.reload();
    } else {
      final url = await controller.getUrl();
      await controller.loadUrl(urlRequest: URLRequest(url: url));
    }
  }

  Future<bool> handleBack() async {
    final controller = _controller;
    if (controller == null) return false;
    if (await controller.canGoBack()) {
      await controller.goBack();
      return true;
    }
    return false;
  }

  void _setCanGoBack(bool value) {
    if (_canGoBack == value) return;
    _canGoBack = value;
    widget.onCanGoBackChanged?.call(value);
  }

  Future<void> _updateCanGoBack() async {
    final controller = _controller;
    if (controller == null || _clearHistoryOnNextPage) {
      _setCanGoBack(false);
      return;
    }
    _setCanGoBack(await controller.canGoBack());
  }

  Future<NavigationActionPolicy> _decideNavigation(
    NavigationAction action,
  ) async {
    final uri = action.request.url;
    if (uri == null) return NavigationActionPolicy.CANCEL;
    switch (_policy.decide(Uri.parse(uri.toString()))) {
      case WebViewNavigationDecision.allowInWebView:
        return NavigationActionPolicy.ALLOW;
      case WebViewNavigationDecision.openExternal:
        await widget.urlLauncher.launchExternalApplication(
          Uri.parse(uri.toString()),
        );
        return NavigationActionPolicy.CANCEL;
      case WebViewNavigationDecision.block:
        return NavigationActionPolicy.CANCEL;
    }
  }

  Future<void> _onDownloadStart(DownloadStartRequest request) async {
    final url = request.url.toString();
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      return;
    }
    try {
      await _downloads.enqueueHttp(
        url: url,
        userAgent: request.userAgent,
        contentDisposition: request.contentDisposition,
        mimeType: request.mimeType,
      );
    } catch (_) {
      // Native channel shows a failure toast for saveBytes; HTTP failures are
      // silent here to avoid a second snackbar dependency in this layer.
    }
  }

  dynamic _onBlobDownload(List<dynamic> args) {
    if (args.isEmpty || args.first is! Map) return null;
    final map = Map<String, dynamic>.from(args.first as Map);
    final action = map['action'] as String?;
    final id = map['id'] as String?;
    if (action == null || id == null) return null;

    switch (action) {
      case 'start':
        _blobBuffers[id] = _BlobIncoming(
          name: (map['name'] as String?) ?? 'strivara-download',
          mime: (map['mime'] as String?) ?? 'application/octet-stream',
        );
      case 'chunk':
        final incoming = _blobBuffers[id];
        final data = map['data'] as String?;
        if (incoming != null && data != null && data.isNotEmpty) {
          incoming.base64.write(data);
        }
      case 'finish':
        final incoming = _blobBuffers.remove(id);
        if (incoming == null) return null;
        _downloads.saveBytes(
          filename: incoming.name,
          base64: incoming.base64.toString(),
          mimeType: incoming.mime,
        );
      case 'fail':
        _blobBuffers.remove(id);
    }
    return null;
  }

  void _onProgressChanged(int progress) {
    if (!mounted) return;
    // Soften cold-start chrome: skip the bar for the first ticks and keep it
    // thin/translucent so a warm SPA paint does not flash a full-width stripe.
    final show = progress >= 20 && progress < 100;
    if (_progress == progress && _showProgress == show) return;
    setState(() {
      _progress = progress;
      _showProgress = show;
    });
  }

  @override
  Widget build(BuildContext context) {
    final brand = BrandColors.of(context).brand;

    return Column(
      children: [
        if (_showProgress)
          Opacity(
            opacity: 0.55,
            child: LinearProgressIndicator(
              value: _progress / 100,
              minHeight: 2,
              color: brand,
              backgroundColor: Colors.transparent,
            ),
          ),
        Expanded(
          child: InAppWebView(
            // Load the server root immediately. Session bootstrap/cookies are
            // prepared by the home screen *before* this widget is mounted.
            initialUrlRequest: URLRequest(url: WebUri.uri(widget.rootUrl)),
            initialUserScripts: _userScripts,
            pullToRefreshController: _pullToRefreshController,
            initialSettings: InAppWebViewSettings(
              javaScriptEnabled: true,
              domStorageEnabled: true,
              databaseEnabled: true,
              useWideViewPort: true,
              loadWithOverviewMode: true,
              allowFileAccess: false,
              allowContentAccess: true,
              thirdPartyCookiesEnabled: true,
              useOnDownloadStart: true,
              supportZoom: true,
              mediaPlaybackRequiresUserGesture: true,
              // Soften first paint: prefer HTTP cache when the server allows it.
              cacheEnabled: true,
              transparentBackground: true,
            ),
            onWebViewCreated: (controller) {
              _controller = controller;
              controller.addJavaScriptHandler(
                handlerName: 'StrivaraDownload',
                callback: _onBlobDownload,
              );
            },
            onProgressChanged: (controller, progress) {
              _onProgressChanged(progress);
            },
            onLoadStop: (controller, url) async {
              final bridge = AppScope.servicesOf(
                context,
                listen: false,
              ).webViewSession;
              await _pullToRefreshController?.endRefreshing();
              // Re-assert chrome CSS after navigation — AT_DOCUMENT_START can
              // miss SPA shells, and a wrong sticky `top` leaves the map mid-page.
              await controller.evaluateJavascript(
                source: webViewMobileChromeScript,
              );
              await controller.evaluateJavascript(
                source: webViewBlobDownloadScript,
              );
              // SPA restoreSession may have rotated the refresh cookie — pull
              // it back into native secure storage so both sides stay aligned.
              final origin = url?.origin ?? widget.rootUrl.origin;
              if (origin.isNotEmpty) {
                try {
                  await bridge.syncWebViewSessionToNative(origin: origin);
                } catch (_) {
                  // Best-effort; native refresh still works with its own token.
                }
              }
              if (_clearHistoryOnNextPage) {
                await controller.clearHistory();
                _clearHistoryOnNextPage = false;
                _setCanGoBack(false);
              } else {
                await _updateCanGoBack();
              }
            },
            onReceivedError: (controller, request, error) async {
              await _pullToRefreshController?.endRefreshing();
            },
            onUpdateVisitedHistory: (controller, url, isReload) {
              _updateCanGoBack();
            },
            shouldOverrideUrlLoading: (controller, action) =>
                _decideNavigation(action),
            onDownloadStartRequest: (controller, request) =>
                _onDownloadStart(request),
          ),
        ),
      ],
    );
  }
}

class _BlobIncoming {
  _BlobIncoming({required this.name, required this.mime});

  final String name;
  final String mime;
  final StringBuffer base64 = StringBuffer();
}
