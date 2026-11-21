import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:strivara/core/config/api_endpoints.dart';
import 'package:strivara/core/config/app_config.dart';
import 'package:strivara/core/services/auth_session_store.dart';
import 'package:strivara/core/services/api_response.dart';
import 'package:strivara/core/services/base_http_client.dart';
import 'package:strivara/core/services/pkce_token_exchanger.dart';
import 'package:strivara/core/services/secure_storage_service.dart';
import 'package:strivara/core/constants/api_constants.dart';
import 'package:strivara/core/models/auth_session.dart';
import 'package:strivara/core/models/app_exception.dart';
import 'package:strivara/core/utils/auth_problem_details.dart';
import 'package:strivara/core/utils/pkce_utils.dart';
import 'package:strivara/core/utils/run_with_cleanup.dart';
import 'package:strivara/core/utils/server_url_resolver.dart';
import 'package:strivara/features/webview/webview_session_bridge.dart';

class AuthService {
  AuthService({
    SecureStorageService? storage,
    AuthSessionStore? sessionStore,
    ServerUrlResolver? urlResolver,
    BaseHttpClient? baseClient,
    http.Client? httpClient,
    AppConfig config = AppConfig.defaults,
    ApiEndpoints? endpoints,
    WebViewSessionBridge? webViewSession,
  }) : _webViewSession = webViewSession {
    final resolvedStorage = storage ?? SecureStorageService();
    _sessionStore =
        sessionStore ??
        AuthSessionStore(storage: resolvedStorage, config: config);
    _urlResolver =
        urlResolver ??
        ServerUrlResolver(storage: resolvedStorage, config: config);
    _http = baseClient ?? BaseHttpClient(httpClient: httpClient);
    _endpoints = endpoints ?? ApiEndpoints(config);
    _exchanger = PkceTokenExchanger(
      sessionStore: _sessionStore,
      http: _http,
      endpoints: _endpoints,
    );
  }

  late final AuthSessionStore _sessionStore;
  late final ServerUrlResolver _urlResolver;
  late final BaseHttpClient _http;
  late final ApiEndpoints _endpoints;
  late final PkceTokenExchanger _exchanger;
  final WebViewSessionBridge? _webViewSession;

  // Store PKCE temporarily during auth flow
  PkcePair? _pkce;
  String? _pendingLoginOrigin;

  // Refreshes are single-flight per session revision. A replacement login may
  // refresh independently without joining a stale request from the old session.
  final Map<String, Future<bool>> _inFlightRefreshes = {};

  /// Single-flight lock for [ensureValidNativeAccessToken].
  Completer<String?>? _ensureAccessInFlight;

  /// Set for the duration of [logout] so the JS bridge rejects new tickets.
  bool _isLoggingOut = false;

  /// Whether a native logout is in progress (bridge should refuse tickets).
  bool get isLoggingOut => _isLoggingOut;

  /// Runs [action], always clearing the in-flight PKCE verifier on failure.
  /// Re-throws [AppException]s unchanged; wraps any other error in an
  /// [AppException] with [fallbackCode].
  Future<T> _withPkceCleanup<T>(
    Future<T> Function() action, {
    required AppErrorCode fallbackCode,
  }) => runWithCleanup(
    action,
    onCleanup: () {
      _pkce = null;
      _pendingLoginOrigin = null;
    },
    fallbackCode: fallbackCode,
  );

  /// Login with username and password using PKCE flow
  /// Returns AuthResult with MFA status or session ID for token exchange
  Future<AuthResult> login(
    String username,
    String password, {
    String? serverUrl,
  }) async {
    // Persist the typed URL immediately (prefs-first) — do not wait for PKCE.
    final url = await _urlResolver.resolve(
      serverUrl: serverUrl,
      save: serverUrl != null && serverUrl.isNotEmpty,
    );
    _pendingLoginOrigin = url;

    // Generate PKCE parameters
    _pkce = PkceUtils.generatePkce();

    final apiUrl = Uri.parse(
      '$url${_endpoints.tokenEndpoint}?code_challenge=${_pkce!.challenge}&code_challenge_method=S256',
    );

    return _withPkceCleanup(() async {
      final data = await _http.postJsonObject(
        apiUrl,
        extraHeaders: {
          ApiConstants.contentTypeHeader:
              ApiConstants.contentTypeFormUrlEncoded,
        },
        rawBody: {'username': username, 'password': password},
        failureCode: AppErrorCode.loginFailed,
      );

      // Check if MFA is required
      if (data['mfa_required'] == true) {
        // Store username for MFA verification
        await _sessionStore.saveLoginUsername(username);

        return AuthResult(
          success: true,
          mfaRequired: true,
          username: data['username'] as String?,
          message: data['message'] as String?,
        );
      }

      // PKCE flow returns session_id for token exchange
      final sessionId = ApiResponse.optionalString(data, 'session_id');

      if (sessionId != null) {
        // Exchange session for tokens
        return _exchangeSessionForTokens(url, sessionId, username);
      }

      throw const AppException(AppErrorCode.noSessionIdReceived);
    }, fallbackCode: AppErrorCode.loginError);
  }

  /// Verify MFA code after initial login using PKCE flow
  Future<AuthResult> verifyMfa(String username, String mfaCode) async {
    final serverUrl = _pendingLoginOrigin ?? await _urlResolver.resolve();

    if (_pkce == null) {
      throw const AppException(AppErrorCode.pkceVerifierMissingRestartLogin);
    }

    // MFA verification with PKCE uses query parameters
    final url = Uri.parse(
      '$serverUrl${_endpoints.mfaVerifyEndpoint}?code_challenge=${_pkce!.challenge}&code_challenge_method=S256',
    );

    return _withPkceCleanup(() async {
      final data = await _http.postJsonObject(
        url,
        jsonBody: {'username': username, 'mfa_code': mfaCode},
        failureCode: AppErrorCode.mfaVerificationFailed,
      );

      // PKCE flow returns session_id for token exchange
      final sessionId = ApiResponse.optionalString(data, 'session_id');

      if (sessionId != null) {
        // Exchange session for tokens
        return _exchangeSessionForTokens(serverUrl, sessionId, username);
      }

      throw const AppException(AppErrorCode.noSessionIdReceived);
    }, fallbackCode: AppErrorCode.mfaVerificationError);
  }

  /// Exchange session ID for tokens using PKCE code verifier
  Future<AuthResult> _exchangeSessionForTokens(
    String serverUrl,
    String sessionId,
    String username,
  ) async {
    if (_pkce == null) {
      throw const AppException(AppErrorCode.pkceVerifierMissingRestartLogin);
    }

    final verifier = _pkce!.verifier;
    // Clear verifier before the network call — one-time exchange.
    _pkce = null;
    _pendingLoginOrigin = null;

    return _exchanger.exchange(
      serverUrl: serverUrl,
      sessionId: sessionId,
      verifier: verifier,
      username: username,
      failureCode: AppErrorCode.tokenExchangeFailed,
    );
  }

  /// Returns a usable native access token, refreshing once if near expiry.
  ///
  /// Concurrent callers share one in-flight Completer. Does not clear the
  /// session on transient refresh failure.
  Future<String?> ensureValidNativeAccessToken() async {
    final existing = _ensureAccessInFlight;
    if (existing != null) return existing.future;

    final completer = Completer<String?>();
    _ensureAccessInFlight = completer;
    try {
      final token = await _ensureValidNativeAccessTokenUnlocked();
      completer.complete(token);
      return token;
    } catch (error, stack) {
      completer.completeError(error, stack);
      rethrow;
    } finally {
      if (identical(_ensureAccessInFlight, completer)) {
        _ensureAccessInFlight = null;
      }
    }
  }

  Future<String?> _ensureValidNativeAccessTokenUnlocked() async {
    final session = await _sessionStore.readSession();
    if (session == null) return null;

    final stillFresh = !DateTime.now()
        .toUtc()
        .add(const Duration(minutes: 2))
        .isAfter(session.accessTokenExpiresAt);
    if (session.accessToken.isNotEmpty && stillFresh) {
      return session.accessToken;
    }

    if (session.refreshToken.isEmpty) {
      await _sessionStore.clearIfCurrent(session);
      return null;
    }

    final refreshed = await refreshToken();
    if (!refreshed) {
      return (await _sessionStore.readSession())?.accessToken;
    }
    return (await _sessionStore.readSession())?.accessToken;
  }

  /// Issues a one-time WebView ticket for the SPA exchange handoff.
  ///
  /// On `401` + `access-token-expired`, runs a single-flight native refresh and
  /// retries the ticket request once. A `404` (older server without the
  /// endpoint) throws without clearing the native session.
  Future<String> requestWebViewTicket() async {
    if (_isLoggingOut) {
      throw const AppException(AppErrorCode.notAuthenticated);
    }

    var access = await ensureValidNativeAccessToken();
    if (access == null || access.isEmpty) {
      throw const AppException(AppErrorCode.notAuthenticated);
    }

    final session = await _sessionStore.readSession();
    if (session == null) {
      throw const AppException(AppErrorCode.notAuthenticated);
    }

    final serverUrl = await _urlResolver.resolve(serverUrl: session.origin);
    final url = Uri.parse('$serverUrl${_endpoints.webviewTicketEndpoint}');

    http.Response response;
    try {
      response = await _http.post(
        url,
        extraHeaders: {
          ApiConstants.authorizationHeader: 'Bearer $access',
        },
      );
    } catch (error) {
      throw AppException(
        AppErrorCode.transientAuthUnavailable,
        cause: error,
      );
    }

    if (response.statusCode == 401 &&
        AuthProblemDetails.isAccessTokenExpired(response.body)) {
      final refreshed = await refreshToken();
      if (!refreshed) {
        throw AppException(
          AppErrorCode.transientAuthUnavailable,
          statusCode: response.statusCode,
          details: ApiResponse.errorDetail(response),
        );
      }
      access = (await _sessionStore.readSession())?.accessToken;
      if (access == null || access.isEmpty) {
        throw const AppException(AppErrorCode.notAuthenticated);
      }
      try {
        response = await _http.post(
          url,
          extraHeaders: {
            ApiConstants.authorizationHeader: 'Bearer $access',
          },
        );
      } catch (error) {
        throw AppException(
          AppErrorCode.transientAuthUnavailable,
          cause: error,
        );
      }
    }

    if (response.statusCode == 404) {
      throw AppException(
        AppErrorCode.webviewTicketUnavailable,
        statusCode: 404,
        details: ApiResponse.errorDetail(response),
      );
    }

    if (response.statusCode == 200) {
      try {
        final data = ApiResponse.decodeJsonObject(response);
        return ApiResponse.requiredString(data, 'ticket');
      } catch (error) {
        throw AppException(
          AppErrorCode.unexpectedResponseFormat,
          cause: error,
          statusCode: response.statusCode,
        );
      }
    }

    if (AuthProblemDetails.shouldWipeNativeSession(
      statusCode: response.statusCode,
      body: response.body,
    )) {
      await _sessionStore.clearIfCurrent(session);
      throw AppException(
        AppErrorCode.sessionExpired,
        statusCode: response.statusCode,
        details: ApiResponse.errorDetail(response),
      );
    }

    throw AppException(
      AppErrorCode.webviewTicketFailed,
      statusCode: response.statusCode,
      details: ApiResponse.errorDetail(response),
    );
  }

  /// Refresh access token using refresh token.
  ///
  /// Refresh is single-flight: concurrent callers share the same in-progress
  /// future and only the first triggers a network round-trip. Because the
  /// server rotates the refresh token on every refresh, allowing parallel
  /// refreshes would let one rotation invalidate the token the others are
  /// using and spuriously clear the session.
  Future<bool> refreshToken() async {
    final session = await _sessionStore.readSession();
    if (session == null) {
      await _sessionStore.clear();
      return false;
    }
    final existing = _inFlightRefreshes[session.revision];
    if (existing != null) {
      return existing;
    }
    final refresh = _refreshToken(session).whenComplete(() {
      _inFlightRefreshes.remove(session.revision);
    });
    _inFlightRefreshes[session.revision] = refresh;
    return refresh;
  }

  Future<bool> _refreshToken(AuthSession session) async {
    final serverUrl = await _urlResolver.resolve(serverUrl: session.origin);
    final refreshToken = session.refreshToken;

    final url = Uri.parse('$serverUrl${_endpoints.refreshEndpoint}');

    final http.Response response;
    try {
      response = await _http.post(
        url,
        extraHeaders: {
          ApiConstants.authorizationHeader: 'Bearer $refreshToken',
        },
      );
    } catch (_) {
      // Transport-level failure (no connectivity, timeout, DNS). This is
      // transient: the refresh token is almost certainly still valid, so keep
      // the session and let the next attempt retry rather than logging the
      // user out on a flaky network.
      return false;
    }

    if (response.statusCode == 200) {
      try {
        final data = ApiResponse.decodeJsonObject(response);
        final newAccessToken = ApiResponse.requiredString(data, 'access_token');
        final newRefreshToken = ApiResponse.requiredString(
          data,
          'refresh_token',
        );
        // Both tokens required — never overwrite the store with a partial pair.
        final returnedSessionId = ApiResponse.requiredString(
          data,
          'session_id',
        );
        final expiresIn = ApiResponse.requiredPositiveInt(data, 'expires_in');

        return await _sessionStore.replaceSessionIfCurrent(
          expected: session,
          accessToken: newAccessToken,
          refreshToken: newRefreshToken,
          sessionId: returnedSessionId,
          expiresInSeconds: expiresIn,
        );
      } catch (_) {
        // 200 with a malformed body is a definitive contract failure, not a
        // transient blip: the stored tokens cannot be trusted. Clear them.
        return _clearSessionAfterRefreshFailure(session);
      }
    }

    // Only wipe on 401/403 + parseable Problem Details slug in the session-
    // invalid set. Bare 401 HTML or unknown types keep the native session.
    if (AuthProblemDetails.shouldWipeNativeSession(
      statusCode: response.statusCode,
      body: response.body,
    )) {
      final current = await _sessionStore.readSession();
      // Peer rotate already moved past this snapshot — keep the newer session.
      if (current != null &&
          (current.revision != session.revision ||
              current.refreshToken != session.refreshToken)) {
        return true;
      }
      return _clearSessionAfterRefreshFailure(session);
    }

    // Other non-success statuses (5xx, 429, plain 401 without URN, ...) are
    // transient or ambiguous: keep the session.
    return false;
  }

  Future<bool> _clearSessionAfterRefreshFailure(AuthSession session) async {
    // Revision-scoped only. clearIfProfileCurrent would wipe a concurrent
    // successful rotation for the same account.
    await _sessionStore.clearIfCurrent(session);
    return false;
  }

  /// Logout and clear all tokens.
  ///
  /// Order: [isLoggingOut]=true → best-effort server logout → clear tokens →
  /// WebView cookie/storage wipe. Local tokens are always cleared.
  Future<bool> logout() async {
    _isLoggingOut = true;
    try {
      // An unreadable store must not block sign-out: treat it as no session so
      // the local clear below still runs.
      final session = await _sessionStore.readSession().then<AuthSession?>(
        (value) => value,
        onError: (Object _) => null,
      );

      bool serverLogoutSuccess = true;

      // Call server-side logout if we have credentials
      if (session != null && session.refreshToken.isNotEmpty) {
        try {
          final serverUrl =
              await _urlResolver.resolve(serverUrl: session.origin);
          final url = Uri.parse('$serverUrl${_endpoints.logoutEndpoint}');
          final response = await _http.post(
            url,
            extraHeaders: {
              ApiConstants.authorizationHeader:
                  'Bearer ${session.refreshToken}',
            },
          );
          serverLogoutSuccess = response.statusCode == 200;
        } catch (e) {
          // Server logout failed (network error, server down, token expired)
          serverLogoutSuccess = false;
        }
      }

      // Always clear local tokens. Server URL may remain as a convenience
      // prefill; tokens must not.
      final origin = session?.origin;
      if (session == null) {
        await _sessionStore.clear();
      } else {
        await _sessionStore.clearIfProfileCurrent(session);
      }
      await _webViewSession?.clearWebViewSession(origin: origin);

      return serverLogoutSuccess;
    } finally {
      _isLoggingOut = false;
    }
  }

  /// Whether a session is stored locally. Never touches the network, so it is
  /// safe to await on the launch path; use [isAuthenticated] to also confirm
  /// the session is still accepted by the server.
  Future<bool> hasStoredSession() async =>
      await _sessionStore.readSession() != null;

  /// Prefs hint that Keystore may hold a session. Never means authenticated.
  Future<bool> hasSessionPresenceHint() =>
      _sessionStore.hasSessionPresenceHint();

  /// Check if user is authenticated
  Future<bool> isAuthenticated() async {
    final session = await _sessionStore.readSession();
    if (session == null) {
      return false;
    }

    if (session.accessToken.isNotEmpty &&
        !DateTime.now()
            .toUtc()
            .add(const Duration(minutes: 2))
            .isAfter(session.accessTokenExpiresAt)) {
      return true;
    }

    if (session.refreshToken.isEmpty) {
      await _sessionStore.clearIfCurrent(session);
      return false;
    }

    // refreshToken() clears the session itself on a definitive rejection and
    // keeps it on a transient failure, so do not clear here — that would log
    // the user out on a temporary network/server blip.
    final refreshed = await refreshToken();
    return refreshed || await _sessionStore.readSession() != null;
  }
}

/// Authentication result model.
///
/// Carries only the flow-control outcome the login UI needs. Issued tokens are
/// never returned here — they are persisted in secure storage by the session
/// store during the PKCE exchange, so nothing downstream has to handle raw
/// tokens.
class AuthResult {
  final bool success;
  final bool mfaRequired;
  final String? username;
  final String? message;

  AuthResult({
    required this.success,
    this.mfaRequired = false,
    this.username,
    this.message,
  });
}
