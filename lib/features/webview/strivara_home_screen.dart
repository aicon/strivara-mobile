import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:strivara/core/services/app_scope.dart';
import 'package:strivara/features/webview/home_web_session_prep.dart';
import 'package:strivara/features/webview/strivara_webview.dart';
import 'package:strivara/features/webview/webview_origin_policy.dart';
import 'package:strivara/features/webview/webview_session_bridge.dart';
import 'package:strivara/l10n/app_localizations.dart';
import 'package:strivara/shared/adaptive/adaptive.dart';

/// Home tab: Strivara server WebView, or a guest empty state when no server URL
/// is configured.
///
/// Fresh page load happens once when the WebView is created (app/session
/// start). Returning to this tab keeps SPA state; pull-to-refresh reloads.
/// After first login the guest→authenticated transition remounts or re-resolves
/// so the stored server URL loads without force-closing the app.
class StrivaraHomeScreen extends StatefulWidget {
  const StrivaraHomeScreen({
    super.key,
    this.isGuest = false,
    this.onSignIn,
  });

  final bool isGuest;
  final VoidCallback? onSignIn;

  @override
  State<StrivaraHomeScreen> createState() => _StrivaraHomeScreenState();
}

class _StrivaraHomeScreenState extends State<StrivaraHomeScreen> {
  final GlobalKey<StrivaraWebViewState> _webViewKey =
      GlobalKey<StrivaraWebViewState>();
  Uri? _rootUrl;
  NativeWebBootstrap? _sessionBootstrap;
  var _loadingUrl = true;
  var _webCanGoBack = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _resolveServerUrl());
  }

  @override
  void didUpdateWidget(covariant StrivaraHomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Guest home is kept alive in IndexedStack; after login re-read storage.
    if (oldWidget.isGuest && !widget.isGuest) {
      setState(() => _loadingUrl = true);
      unawaited(_resolveServerUrl());
    }
  }

  Future<void> _resolveServerUrl() async {
    final services = AppScope.servicesOf(context, listen: false);
    final stored = await services.secureStorage.getServerUrl();

    // After process death Keystore can briefly look empty → UI says guest while
    // auth_session_v2 still exists. Seed cookies whenever a refresh token is
    // present so the SPA does not force a second login.
    final session = await services.authSession.readSession();
    final hasNativeRefresh = session?.refreshToken.isNotEmpty ?? false;
    NativeWebBootstrap? bootstrap;
    if (!widget.isGuest || hasNativeRefresh) {
      // Prefer the mobile single-flight refresh first so bootstrap does not
      // race a parallel `/auth/refresh` on the same rotated refresh token.
      if (hasNativeRefresh) {
        try {
          await services.auth.isAuthenticated().timeout(
            const Duration(seconds: 8),
          );
        } catch (_) {
          // Transient; cookie/bootstrap may still restore the SPA.
        }
      }
      // Hard timeout: never leave the home tab on a spinner for network/cookie.
      bootstrap = await HomeWebSessionPrep.prepare(
        bootstrap: services.webViewSession.bootstrapWebSession,
        syncCookies: services.webViewSession.syncNativeSessionToWebView,
      );
    }

    if (!mounted) return;
    setState(() {
      _loadingUrl = false;
      _sessionBootstrap = bootstrap;
      if (stored == null || stored.isEmpty) {
        _rootUrl = null;
      } else {
        try {
          _rootUrl = WebViewOriginPolicy.rootUriFromServerUrl(stored);
        } catch (_) {
          _rootUrl = null;
        }
      }
    });
  }

  Future<bool> _onWillPop() async {
    if (!_webCanGoBack) return true;
    final handled = await _webViewKey.currentState?.handleBack() ?? false;
    return !handled;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    if (_loadingUrl) {
      return const AdaptiveScaffold(
        body: Center(child: AdaptiveLoadingIndicator()),
      );
    }

    final root = _rootUrl;
    if (root == null) {
      return AdaptiveScaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AdaptiveEmptyStateText(message: l10n.webViewServerRequired),
                if (widget.isGuest && widget.onSignIn != null) ...[
                  const SizedBox(height: 16),
                  AdaptiveButton(
                    label: l10n.signInConnectServer,
                    onPressed: widget.onSignIn,
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }

    return PopScope(
      canPop: !_webCanGoBack,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        await _onWillPop();
      },
      child: AdaptiveScaffold(
        // Top/status only: the parent tab scaffold owns the bottom inset, and
        // a bottom SafeArea here left a dead strip above the native tab bar.
        safeArea: false,
        body: SafeArea(
          bottom: false,
          child: StrivaraWebView(
            key: _webViewKey,
            rootUrl: root,
            sessionBootstrap: _sessionBootstrap,
            onCanGoBackChanged: (canGoBack) {
              if (!mounted) return;
              setState(() => _webCanGoBack = canGoBack);
            },
          ),
        ),
      ),
    );
  }
}
