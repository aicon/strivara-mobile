import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:material_ui/material_ui.dart';
import 'package:strivara/core/models/app_exception.dart';
import 'package:strivara/core/services/app_scope.dart';
import 'package:strivara/core/services/platform/url_launcher_service.dart';
import 'package:strivara/core/theme/app_theme_tokens.dart';
import 'package:strivara/core/theme/brand_colors.dart';
import 'package:strivara/features/webview/webview_blob_download_script.dart';
import 'package:strivara/features/webview/webview_download_service.dart';
import 'package:strivara/features/webview/webview_load_error.dart';
import 'package:strivara/features/webview/webview_load_error_overlay.dart';
import 'package:strivara/features/webview/webview_mobile_chrome_script.dart';
import 'package:strivara/features/webview/webview_origin_policy.dart';
import 'package:strivara/features/webview/webview_session_bridge.dart';

/// Embedded Strivara server UI.
///
/// Behaviour:
/// - JavaScript + DOM storage on
/// - Cold start loads the configured origin root once; pull-to-refresh reloads
/// - Same-origin navigations stay inside; other http(s) → system browser
/// - Back uses WebView history first
/// - File chooser via plugin; HTTP + blob downloads via [WebViewDownloadService]
/// - Mobile chrome: hide web brand header; flush web bottom nav to native tabs
/// - AT_DOCUMENT_START injects `window.StrivaraNative` before Vue boot
/// - Ticket dual-session via `StrivaraAuth` JS handlers (no shared refresh cookie)
/// - Main-frame load failures show a native overlay (never chromewebdata UX)
class StrivaraWebView extends StatefulWidget {
  const StrivaraWebView({
    super.key,
    required this.rootUrl,
    this.downloadService,
    this.urlLauncher = const UrlLauncherService(),
    this.onCanGoBackChanged,
    this.onOpenNativeLogin,
    this.onNativeLogout,
  });

  final Uri rootUrl;
  final WebViewDownloadService? downloadService;
  final UrlLauncherService urlLauncher;
  final ValueChanged<bool>? onCanGoBackChanged;

  /// SPA gate → native login form (Settings / menu parity).
  final VoidCallback? onOpenNativeLogin;

  /// SPA logout → native AuthService.logout + guest UI.
  final Future<void> Function()? onNativeLogout;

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
  var _rendererGeneration = 0;
  final _blobBuffers = <String, _BlobIncoming>{};

  WebViewLoadError? _loadError;
  var _retrying = false;
  Uri? _lastGoodUrl;
  StreamSubscription<bool>? _onlineSub;
  var _autoRetryScheduled = false;

  UnmodifiableListView<UserScript> get _userScripts => UnmodifiableListView([
        UserScript(
          source: webViewMobileChromeScript,
          injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
        ),
        UserScript(
          source: strivaraNativeBridgeUserScript,
          injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
        ),
      ]);

  @visibleForTesting
  WebViewLoadError? get debugLoadError => _loadError;

  @visibleForTesting
  bool get debugRetrying => _retrying;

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
  void didChangeDependencies() {
    super.didChangeDependencies();
    final brand = BrandColors.of(context).brand;
    _pullToRefreshController?.setColor(brand);
    _onlineSub ??= AppScope.servicesOf(context, listen: false)
        .connectivity
        .onOnlineChanged
        .listen(_onOnlineChanged);
  }

  @override
  void didUpdateWidget(covariant StrivaraWebView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.rootUrl != widget.rootUrl) {
      _policy = WebViewOriginPolicy(widget.rootUrl);
      _lastGoodUrl = null;
      unawaited(reloadRoot());
    }
  }

  @override
  void dispose() {
    _onlineSub?.cancel();
    super.dispose();
  }

  void _onOnlineChanged(bool online) {
    if (!online || _loadError == null || _retrying || _autoRetryScheduled) {
      return;
    }
    _autoRetryScheduled = true;
    // Debounce flapping radios; keep the manual retry button available.
    Future<void>.delayed(const Duration(milliseconds: 400), () {
      _autoRetryScheduled = false;
      if (!mounted || _loadError == null || _retrying) return;
      unawaited(retryLoad());
    });
  }

  /// Loads the configured server root and clears history after the first paint
  /// so the hardware back button does not re-enter deep links from a prior tab
  /// visit.
  Future<void> reloadRoot() async {
    await _loadTarget(
      webViewRetryUrl(rootUrl: widget.rootUrl, lastGoodUrl: null),
      clearHistory: true,
    );
  }

  /// Explicit retry after a main-frame failure (never chromewebdata reload).
  Future<void> retryLoad() async {
    if (!mounted || _retrying) return;
    setState(() {
      _loadError = null;
      _retrying = true;
      _showProgress = true;
      _progress = 10;
    });

    try {
      final services = AppScope.servicesOf(context, listen: false);
      await services.auth.ensureValidNativeAccessToken();
    } catch (_) {
      // Offline / transient: keep native session; still attempt the page load.
    }
    if (!mounted) return;

    final target = webViewRetryUrl(
      rootUrl: widget.rootUrl,
      lastGoodUrl: _lastGoodUrl,
    );
    await _loadTarget(target, clearHistory: _lastGoodUrl == null);
  }

  Future<void> _loadTarget(Uri target, {required bool clearHistory}) async {
    final controller = _controller;
    if (controller == null) return;
    if (clearHistory) {
      _clearHistoryOnNextPage = true;
      _setCanGoBack(false);
    }
    await controller.loadUrl(
      urlRequest: URLRequest(url: WebUri.uri(target)),
    );
  }

  /// Remounts a fresh WebView after the Android renderer is killed.
  void _remountAfterRendererGone() {
    if (!mounted) return;
    setState(() {
      _controller = null;
      _rendererGeneration++;
      _clearHistoryOnNextPage = true;
      _canGoBack = false;
      _progress = 0;
      _showProgress = false;
      _loadError = null;
      _retrying = false;
    });
    widget.onCanGoBackChanged?.call(false);
  }

  Future<void> _onPullToRefresh() async {
    if (_loadError != null || _retrying) {
      await retryLoad();
      await _pullToRefreshController?.endRefreshing();
      return;
    }
    final controller = _controller;
    if (controller == null) {
      await _pullToRefreshController?.endRefreshing();
      return;
    }
    // Prefer loadUrl of a known-good Strivara URL over reload() so a prior
    // chromewebdata document cannot stick in history.
    final target = webViewRetryUrl(
      rootUrl: widget.rootUrl,
      lastGoodUrl: _lastGoodUrl,
    );
    await controller.loadUrl(
      urlRequest: URLRequest(url: WebUri.uri(target)),
    );
  }

  Future<bool> handleBack() async {
    if (_loadError != null) return false;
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
    if (controller == null || _clearHistoryOnNextPage || _loadError != null) {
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

  /// Live WebView URL, or `null` when still unset / about:blank / data:.
  Future<Uri?> _liveHttpUrl() async {
    final current = await _controller?.getUrl();
    if (current == null) return null;
    final uri = Uri.tryParse(current.toString());
    if (uri == null) return null;
    final scheme = uri.scheme.toLowerCase();
    if (scheme == 'about' || scheme == 'data' || scheme.isEmpty) {
      return null;
    }
    return uri;
  }

  /// Origin check for bridge calls.
  ///
  /// During SPA boot `restoreSession` may call the bridge while Chromium still
  /// reports `about:blank`. In that window we trust [widget.rootUrl] when it
  /// matches [expected]; a later navigation to a foreign origin is rejected.
  Future<bool> _urlTrustedFor(Uri expected) async {
    final live = await _liveHttpUrl();
    if (live != null) {
      return WebViewOriginPolicy.sameOrigin(live, expected);
    }
    return WebViewOriginPolicy.sameOrigin(widget.rootUrl, expected);
  }

  Future<bool> _isTrustedSessionOrigin(
    Future<String?> Function() readSessionOrigin,
  ) async {
    final origin = await readSessionOrigin();
    if (origin == null || origin.isEmpty) return false;
    late final Uri expected;
    try {
      expected = Uri.parse(origin);
    } catch (_) {
      return false;
    }
    return _urlTrustedFor(expected);
  }

  Future<bool> _isTrustedConfiguredOrigin() async {
    return _urlTrustedFor(widget.rootUrl);
  }

  Future<dynamic> _onStrivaraAuth(List<dynamic> args) async {
    final services = AppScope.servicesOf(context, listen: false);
    final action = args.isNotEmpty ? args.first?.toString() : null;
    switch (action) {
      case 'requestWebViewTicket':
        final session = await services.authSession.readSession();
        final trusted = await _isTrustedSessionOrigin(
          () async => session?.origin,
        );
        if (!trusted || session == null) {
          throw const AppException(AppErrorCode.notAuthenticated);
        }
        return services.auth.requestWebViewTicket();
      case 'openNativeLogin':
        if (!await _isTrustedConfiguredOrigin()) {
          throw const AppException(AppErrorCode.notAuthenticated);
        }
        widget.onOpenNativeLogin?.call();
        return null;
      case 'requestNativeLogout':
        final trustedSession = await _isTrustedSessionOrigin(
          () async => (await services.authSession.readSession())?.origin,
        );
        if (!trustedSession && !await _isTrustedConfiguredOrigin()) {
          throw const AppException(AppErrorCode.notAuthenticated);
        }
        final handler = widget.onNativeLogout;
        if (handler != null) {
          await handler();
        }
        return null;
      default:
        throw AppException(
          AppErrorCode.unexpectedResponseFormat,
          details: 'Unknown StrivaraAuth action: $action',
        );
    }
  }

  void _setMainFrameError(WebViewLoadError error) {
    if (!mounted) return;
    setState(() {
      _loadError = error;
      _retrying = false;
      _showProgress = false;
      _canGoBack = false;
    });
    widget.onCanGoBackChanged?.call(false);
  }

  void _onMainFrameResourceError(
    WebResourceRequest request,
    WebResourceError error,
  ) {
    if (!isWebViewMainFrameFailure(isForMainFrame: request.isForMainFrame)) {
      return;
    }
    _setMainFrameError(
      WebViewLoadError(
        kind: webViewLoadErrorKindForResourceError(error.type),
        failedUrl: Uri.tryParse(request.url.toString()),
      ),
    );
  }

  void _onMainFrameHttpError(
    WebResourceRequest request,
    WebResourceResponse response,
  ) {
    if (!isWebViewMainFrameFailure(isForMainFrame: request.isForMainFrame)) {
      return;
    }
    final kind = webViewLoadErrorKindForHttpStatus(response.statusCode);
    if (kind == null) return;
    _setMainFrameError(
      WebViewLoadError(
        kind: kind,
        failedUrl: Uri.tryParse(request.url.toString()),
      ),
    );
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
    if (!mounted || _loadError != null) return;
    final show = progress >= 20 && progress < 100;
    if (_progress == progress && _showProgress == show) return;
    setState(() {
      _progress = progress;
      _showProgress = show;
    });
  }

  Future<void> _onLoadStop(InAppWebViewController controller, WebUri? url) async {
    await _pullToRefreshController?.endRefreshing();
    await controller.evaluateJavascript(source: webViewMobileChromeScript);
    await controller.evaluateJavascript(source: webViewBlobDownloadScript);

    final parsed = url != null ? Uri.tryParse(url.toString()) : null;
    final good = parsed != null &&
        (parsed.isScheme('http') || parsed.isScheme('https')) &&
        WebViewOriginPolicy.sameOrigin(parsed, widget.rootUrl);

    if (!mounted) return;

    if (_retrying && good && _loadError == null) {
      setState(() {
        _retrying = false;
        _lastGoodUrl = parsed;
        _showProgress = false;
      });
    } else if (_loadError == null && good) {
      _lastGoodUrl = parsed;
      if (_retrying) {
        setState(() => _retrying = false);
      }
    }

    if (_clearHistoryOnNextPage && _loadError == null) {
      await controller.clearHistory();
      _clearHistoryOnNextPage = false;
      _setCanGoBack(false);
    } else {
      await _updateCanGoBack();
    }
  }

  @override
  Widget build(BuildContext context) {
    final brand = BrandColors.of(context).brand;
    final loadError = _loadError;

    return Column(
      children: [
        if (_showProgress && loadError == null)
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
          child: Stack(
            fit: StackFit.expand,
            children: [
              InAppWebView(
                key: ValueKey('strivara-webview-$_rendererGeneration'),
                initialUrlRequest:
                    URLRequest(url: WebUri.uri(widget.rootUrl)),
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
                  cacheEnabled: true,
                  transparentBackground: true,
                  // SPA follows prefers-color-scheme from Activity night mode
                  // (ThemeMode.system); do not algorithmic-darken the page.
                  algorithmicDarkeningAllowed: false,
                ),
                onWebViewCreated: (controller) {
                  _controller = controller;
                  controller.addJavaScriptHandler(
                    handlerName: 'StrivaraDownload',
                    callback: _onBlobDownload,
                  );
                  controller.addJavaScriptHandler(
                    handlerName: 'StrivaraAuth',
                    callback: _onStrivaraAuth,
                  );
                },
                onProgressChanged: (controller, progress) {
                  _onProgressChanged(progress);
                },
                onLoadStop: (controller, url) => _onLoadStop(controller, url),
                onReceivedError: (controller, request, error) async {
                  await _pullToRefreshController?.endRefreshing();
                  _onMainFrameResourceError(request, error);
                },
                onReceivedHttpError: (controller, request, response) async {
                  _onMainFrameHttpError(request, response);
                },
                onUpdateVisitedHistory: (controller, url, isReload) {
                  _updateCanGoBack();
                },
                shouldOverrideUrlLoading: (controller, action) =>
                    _decideNavigation(action),
                onDownloadStartRequest: (controller, request) =>
                    _onDownloadStart(request),
                onRenderProcessGone: (controller, detail) {
                  _remountAfterRendererGone();
                },
              ),
              if (loadError != null || _retrying)
                WebViewLoadErrorOverlay(
                  key: const ValueKey('webview-load-error-overlay'),
                  error: loadError ??
                      const WebViewLoadError(
                        kind: WebViewLoadErrorKind.offline,
                      ),
                  retrying: _retrying,
                  onRetry: () => unawaited(retryLoad()),
                ),
            ],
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
