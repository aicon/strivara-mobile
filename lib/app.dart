import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:strivara/core/navigation/app_router.dart';
import 'package:strivara/core/services/app_scope.dart';
import 'package:strivara/core/services/app_services.dart';
import 'package:strivara/core/services/auth_service.dart';
import 'package:strivara/core/services/diagnostics_service.dart';
import 'package:strivara/features/auth/controllers/auth_session_controller.dart';
import 'package:strivara/shared/adaptive/adaptive.dart';

class App extends StatefulWidget {
  const App({
    super.key,
    this.services,
    this.authService,
    this.sessionController,
  });

  final AppServices? services;
  final AuthService? authService;
  final AuthSessionController? sessionController;

  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> with WidgetsBindingObserver {
  late final AppServices _services;
  late final AuthSessionController _sessionController;
  late final bool _ownsSessionController;
  late final GoRouter _router;
  StreamSubscription<Uri>? _widgetLinkSubscription;

  @override
  void initState() {
    super.initState();
    // Production always injects `services` from the composition root (`main`).
    // A locally-constructed fallback keeps `App()` self-sufficient for tests
    // that build it without supplying services — there is no shared global.
    _services = widget.services ?? AppServices();
    WidgetsBinding.instance.addObserver(this);
    _ownsSessionController = widget.sessionController == null;
    _sessionController =
        widget.sessionController ??
        AuthSessionController(
          authService: widget.authService ?? _services.auth,
        );
    // The router redirects declaratively off the session state; no manual
    // listener/setState is needed here (see `app_router.dart`).
    _router = buildAppRouter(
      session: _sessionController,
      onLoginSuccess: _onLoginSuccess,
      onLogout: _onLogout,
    );
    // Bootstrap the initial session only for controllers we own; an injected
    // controller (in tests) is set up by whoever supplied it.
    if (_ownsSessionController) {
      unawaited(_bootstrapOwnedSession());
    }
    // Cold-start revalidate / unreadable→authenticated promotion must refresh
    // the home widget (JWT weekly summaries) without waiting for another resume.
    _sessionController.addListener(_onSessionControllerChanged);
    // Attach Health Connect write-on-stop before any recording can finish, then
    // restore the last activity-type pick and any durable in-progress recording
    // before the map mounts.
    _services.ensureHealthWriteAttached();
    // Android startup location/notifications/Always run in MainActivity
    // (H02-style). iOS still needs an early Geolocator Always prompt here.
    unawaited(_requestIosStartupLocationPermission());
    unawaited(
      _services.activityRecordingController.restoreSelectedActivityType(),
    );
    unawaited(
      _services.activityRecordingController.recoverActiveRecording(),
    );
    unawaited(_startHomeWidgetBridge());
  }

  /// Heals prefs URL, imports any WebView-rotated refresh cookie, then
  /// initializes session so the first revalidate does not clear a still-valid
  /// peer-rotated login.
  Future<void> _bootstrapOwnedSession() async {
    try {
      await _services.secureStorage.getServerUrl();
    } catch (_) {
      // Prefs/Keystore heal is best-effort.
    }
    await _importWebViewSessionToNative();
    await _sessionController.initialize();
  }

  Future<void> _requestIosStartupLocationPermission() async {
    if (defaultTargetPlatform != TargetPlatform.iOS) return;
    try {
      await _services.location.requestPermission();
    } catch (_) {
      // Best-effort; recording / Device access can retry later.
    }
  }

  Future<void> _startHomeWidgetBridge() async {
    await _services.homeWidgetController.start();
    final initial = await _services.appLinks.getInitialLink();
    if (initial != null) {
      await _services.homeWidgetController.handleDeepLink(initial);
    }
    _widgetLinkSubscription = _services.appLinks.uriLinkStream.listen((uri) {
      unawaited(_services.homeWidgetController.handleDeepLink(uri));
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sessionController.removeListener(_onSessionControllerChanged);
    _widgetLinkSubscription?.cancel();
    _services.homeWidgetController.dispose();
    _router.dispose();
    if (_ownsSessionController) {
      _sessionController.dispose();
    }
    super.dispose();
  }

  void _onSessionControllerChanged() {
    if (_sessionController.isAuthenticated) {
      unawaited(_services.homeWidgetController.refresh());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    _services.diagnostics.recordBreadcrumbSync(
      DiagnosticsEvents.appLifecycleChanged,
      details: {'state': state.name},
    );
    if (state == AppLifecycleState.resumed) {
      unawaited(_onAppResumed());
    }
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      // Pull SPA-rotated refresh cookie into Keystore before process death.
      unawaited(_importWebViewSessionToNative());
      unawaited(_services.diagnostics.flush());
    }
  }

  Future<void> _onAppResumed() async {
    // Cookie import must precede revalidate so Bearer refresh uses T_latest.
    await _importWebViewSessionToNative();
    await _sessionController.revalidate();
    unawaited(_services.homeWidgetController.refresh());
    unawaited(_services.activityUploadQueue.drain());
    if (_services.config.healthSyncEnabled) {
      unawaited(_autoSyncHealthOnResume());
    }
    unawaited(_services.reconnectRememberedSensors());
    unawaited(
      _services.activityRecordingController.recoverActiveRecording(),
    );
  }

  Future<void> _importWebViewSessionToNative() async {
    try {
      final origin =
          await _services.secureStorage.getServerUrl() ??
          (await _services.authSession.readSession())?.origin;
      if (origin == null || origin.isEmpty) return;
      await _services.webViewSession
          .syncWebViewSessionToNative(origin: origin)
          .timeout(const Duration(seconds: 2));
    } catch (_) {
      // Best-effort; revalidate still runs with whatever Keystore holds.
    }
  }

  Future<void> _autoSyncHealthOnResume() async {
    try {
      await _services.healthSyncService.autoSyncOnResume();
    } catch (error) {
      _services.diagnostics.recordBreadcrumbSync(
        DiagnosticsEvents.healthAutoSyncFailed,
        details: {'type': error.runtimeType.toString()},
      );
    }
  }

  void _onLoginSuccess() {
    _sessionController.markAuthenticated();
    // Seed WebView refresh cookie so the SPA restores without a second login.
    unawaited(_services.webViewSession.syncNativeSessionToWebView());
    // Activities recorded in guest mode have no connection yet. Draining now
    // binds that offline backlog to the newly-connected account and uploads it.
    unawaited(_services.activityUploadQueue.drain());
    // Weekly widget uses JWT summaries — push a fresh snapshot now that auth
    // exists (resume alone is not enough if the user stays in the app).
    unawaited(_services.homeWidgetController.refresh());
  }

  void _onLogout() {
    // Local-first: signing out drops back to the map in guest mode rather than
    // gating the app behind the login screen.
    unawaited(_services.webViewSession.clearWebViewSession());
    _sessionController.continueAsGuest();
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      services: _services,
      // Rebuild the localized app tree when the user changes languages, and the
      // whole tree when the unit preference changes so every stat re-renders.
      child: ListenableBuilder(
        listenable: Listenable.merge([
          _services.localeController,
          _services.measurementSystemController,
        ]),
        builder: (context, _) => AdaptiveApp.router(
          title: 'Strivara',
          routerConfig: _router,
          locale: _services.localeController.locale,
        ),
      ),
    );
  }
}
