import 'dart:async';

import 'package:strivara/core/services/auth_service.dart';
import 'package:strivara/shared/state/safe_notifier.dart';

/// The high-level session state that drives top-level routing.
///
/// The app is local-first: recording and local storage never require a server,
/// so the app launches straight into local-only [guest] mode. Users connect a
/// server later (from Settings) to enable uploads and server features, and
/// signing out simply drops back to [guest].
enum SessionMode {
  /// The initial session check is still running (splash).
  loading,

  /// Local-only mode with no server session: activities are recorded and
  /// stored locally and uploads are deferred until sign-in. This is the
  /// default whenever there is no valid server session (launch, sign-out,
  /// session expiry).
  guest,

  /// A valid server session exists; uploads and server features are enabled.
  authenticated,
}

class AuthSessionController extends SafeNotifier {
  AuthSessionController({required this._authService});

  final AuthService _authService;

  /// Upper bound for one secure-storage read attempt on launch.
  ///
  /// After process death Android Keystore can be slow; we retry once before
  /// falling back to guest + background revalidate.
  static const _initializeTimeout = Duration(seconds: 5);

  SessionMode _mode = SessionMode.loading;

  /// Set when the stored session could not be read (secure storage
  /// unavailable / timed out / presence hint without readable Keystore).
  /// The session may still exist, so [revalidate] retries. Never treat the
  /// prefs presence hint alone as authenticated.
  bool _sessionUnreadable = false;

  /// [revalidate] was requested while [SessionMode.loading] (common on cold
  /// start when `resumed` fires during splash). Run after [initialize].
  bool _pendingRevalidate = false;

  SessionMode get mode => _mode;
  bool get isLoading => _mode == SessionMode.loading;
  bool get isAuthenticated => _mode == SessionMode.authenticated;
  bool get isGuest => _mode == SessionMode.guest;

  /// Whether launch could not confirm presence/absence of a stored session.
  bool get sessionUnreadable => _sessionUnreadable;

  /// Resolves the initial session on launch. A valid server session restores
  /// the authenticated experience; otherwise the app starts local-first in
  /// [SessionMode.guest] so the user lands on the map without a login gate.
  Future<void> initialize() async {
    _mode = SessionMode.loading;
    notify();

    try {
      final result = await _readStoredSessionMode();
      _mode = result.mode;
      _sessionUnreadable = result.unreadable;
    } catch (_) {
      // Secure storage unavailable or stalled past both attempts: stay usable
      // in guest UI, mark unreadable, retry via [revalidate]. Do not clear the
      // remembered server URL.
      _mode = SessionMode.guest;
      _sessionUnreadable = true;
    }
    notify();

    final shouldRevalidate =
        _mode == SessionMode.authenticated ||
        _sessionUnreadable ||
        _pendingRevalidate;
    _pendingRevalidate = false;
    if (shouldRevalidate) {
      unawaited(revalidate());
    }
  }

  Future<({SessionMode mode, bool unreadable})> _readStoredSessionMode() async {
    try {
      return await _probeStoredSession().timeout(_initializeTimeout);
    } on TimeoutException {
      // Keystore often stalls once right after process death; one retry.
      return await _probeStoredSession().timeout(_initializeTimeout);
    }
  }

  Future<({SessionMode mode, bool unreadable})> _probeStoredSession() async {
    final hasSession = await _authService.hasStoredSession();
    if (hasSession) {
      return (mode: SessionMode.authenticated, unreadable: false);
    }

    // Prefs hint says Keystore should have a session, but the read came back
    // empty/failed soft — do not silently accept guest; retry via revalidate.
    if (await _authService.hasSessionPresenceHint()) {
      // One immediate re-read for a transient empty Keystore reply.
      final again = await _authService.hasStoredSession();
      if (again) {
        return (mode: SessionMode.authenticated, unreadable: false);
      }
      return (mode: SessionMode.guest, unreadable: true);
    }

    // No hint and no session: genuine guest. Still double-check once.
    final again = await _authService.hasStoredSession();
    return (
      mode: again ? SessionMode.authenticated : SessionMode.guest,
      unreadable: false,
    );
  }

  void markAuthenticated() {
    _sessionUnreadable = false;
    _setMode(SessionMode.authenticated);
  }

  /// Drops to local-only "guest" mode (used on launch, after signing out, and
  /// when a server session expires). Activities keep recording locally and
  /// uploads resume once the user signs in again.
  void continueAsGuest() {
    _sessionUnreadable = false;
    _setMode(SessionMode.guest);
  }

  /// Re-checks the active session when the app resumes from background.
  ///
  /// Only acts on an authenticated session, so it is safe to call on every
  /// app-resumed lifecycle event (guest/loading are left untouched) unless
  /// [sessionUnreadable] — then we retry Keystore without treating the prefs
  /// hint as proof of login. When the session has expired the mode drops back
  /// to [SessionMode.guest]. A read failure while authenticated keeps the
  /// current mode and leaves the remembered server URL alone.
  Future<void> revalidate() async {
    if (_mode == SessionMode.loading) {
      _pendingRevalidate = true;
      return;
    }
    final retryingUnreadable = _mode == SessionMode.guest && _sessionUnreadable;
    if (_mode != SessionMode.authenticated && !retryingUnreadable) {
      return;
    }
    final bool stillAuthenticated;
    try {
      stillAuthenticated = await _authService.isAuthenticated();
    } catch (_) {
      // Keep unreadable so a later resume retries; do not clear URL/hint.
      if (retryingUnreadable) {
        _sessionUnreadable = true;
      }
      return;
    }
    if (retryingUnreadable) {
      if (stillAuthenticated) {
        _sessionUnreadable = false;
        _setMode(SessionMode.authenticated);
      } else if (await _authService.hasSessionPresenceHint()) {
        // Hint still set but tokens not usable yet — keep retrying.
        _sessionUnreadable = true;
      } else {
        _sessionUnreadable = false;
      }
    } else if (!stillAuthenticated) {
      _sessionUnreadable = false;
      _setMode(SessionMode.guest);
    }
  }

  void _setMode(SessionMode mode) {
    if (_mode == mode) {
      return;
    }
    _mode = mode;
    notify();
  }
}
