import 'dart:convert';
import 'dart:io';

import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:strivara/core/config/app_config.dart';
import 'package:strivara/core/models/auth_session.dart';
import 'package:strivara/core/services/auth_session_store.dart';
import 'package:strivara/core/services/diagnostics_service.dart';

/// Access + CSRF tokens for the SPA after a native login (no second form).
class NativeWebBootstrap {
  const NativeWebBootstrap({
    required this.accessToken,
    required this.csrfToken,
    required this.sessionId,
    required this.expiresIn,
    required this.refreshTokenExpiresIn,
  });

  final String accessToken;
  final String csrfToken;
  final String sessionId;
  final int expiresIn;
  final int refreshTokenExpiresIn;

  Map<String, Object?> toJson() => {
    'access_token': accessToken,
    'csrf_token': csrfToken,
    'session_id': sessionId,
    'token_type': 'bearer',
    'expires_in': expiresIn,
    'refresh_token_expires_in': refreshTokenExpiresIn,
  };

  /// AT_DOCUMENT_START script: expose bootstrap + short-circuit first
  /// `POST …/auth/refresh` so the shipped SPA restores without a cookie race.
  String toUserScriptSource() {
    final payload = jsonEncode(toJson());
    return '''
(function(){
  var boot=$payload;
  window.__strivaraNativeBootstrap=boot;
  var orig=window.fetch.bind(window);
  var used=false;
  window.fetch=function(input,init){
    try{
      var url=typeof input==='string'?input:(input&&input.url)||'';
      var method=((init&&init.method)||(typeof input==='object'&&input&&input.method)||'GET');
      method=String(method).toUpperCase();
      if(!used && method==='POST' && /\\/auth\\/refresh\\/?(\\?|\$)/.test(String(url))){
        used=true;
        window.fetch=orig;
        return Promise.resolve(new Response(JSON.stringify(boot),{
          status:200,
          headers:{'Content-Type':'application/json'}
        }));
      }
    }catch(e){}
    return orig(input,init);
  };
})();
''';
  }
}

/// Minimal cookie jar used by [WebViewSessionBridge] (real or fake).
abstract class WebViewCookieJar {
  Future<void> setRefreshCookie({
    required WebUri url,
    required String name,
    required String value,
    required String path,
    required int expiresDate,
    required int maxAge,
    required bool isSecure,
    String? domain,
  });

  Future<String?> readRefreshCookie({
    required WebUri url,
    required String name,
  });

  Future<void> deleteRefreshCookie({
    required WebUri url,
    required String name,
    required String path,
  });

  Future<void> flush();
}

/// [WebViewCookieJar] backed by `flutter_inappwebview` [CookieManager].
class InAppWebViewCookieJar implements WebViewCookieJar {
  InAppWebViewCookieJar([CookieManager? cookieManager])
    : _cookies = cookieManager ?? CookieManager.instance();

  final CookieManager _cookies;

  @override
  Future<void> setRefreshCookie({
    required WebUri url,
    required String name,
    required String value,
    required String path,
    required int expiresDate,
    required int maxAge,
    required bool isSecure,
    String? domain,
  }) async {
    await _cookies.setCookie(
      url: url,
      name: name,
      value: value,
      path: path,
      domain: domain,
      expiresDate: expiresDate,
      maxAge: maxAge,
      isSecure: isSecure,
      isHttpOnly: true,
      // Lax survives the first same-site navigation more reliably than Strict
      // when the cookie is injected via CookieManager rather than Set-Cookie.
      sameSite: HTTPCookieSameSitePolicy.LAX,
    );
  }

  @override
  Future<String?> readRefreshCookie({
    required WebUri url,
    required String name,
  }) async {
    final cookie = await _cookies.getCookie(url: url, name: name);
    final value = cookie?.value;
    return value is String ? value : value?.toString();
  }

  @override
  Future<void> deleteRefreshCookie({
    required WebUri url,
    required String name,
    required String path,
  }) async {
    await _cookies.deleteCookie(url: url, name: name, path: path);
  }

  @override
  Future<void> flush() async {
    // Android CookieManager.flush can block when no WebView is alive yet.
    try {
      await _cookies.flush().timeout(const Duration(seconds: 2));
    } catch (_) {
      // Best-effort persistence; setCookie still applies to later loads.
    }
  }
}

/// Bridges the native auth session into the Strivara WebView.
///
/// The SPA keeps access/CSRF tokens in memory and restores them via
/// `POST /auth/refresh` using the HttpOnly `strivara_refresh_token` cookie.
/// Native login issues the same refresh JWT in the JSON body (no cookie).
///
/// [bootstrapWebSession] exchanges that native refresh for a *web* token
/// response (cookie + CSRF), writes the cookie into the WebView jar, and
/// returns tokens for a document-start UserScript so restore works even when
/// CookieManager races the first navigation.
///
/// Session lifetime follows the server refresh JWT. Each successful web
/// bootstrap refresh slides cookie `maxAge` / `expires` from
/// `refresh_token_expires_in` (fallback: [refreshMaxAgeDays]).
class WebViewSessionBridge {
  WebViewSessionBridge({
    required AuthSessionStore sessionStore,
    required AppConfig config,
    DiagnosticsRecorder? diagnostics,
    WebViewCookieJar? cookieJar,
    HttpClient Function()? httpClientFactory,
  }) : _sessionStore = sessionStore,
       _config = config,
       _diagnostics = diagnostics ?? const NoopDiagnosticsRecorder(),
       _cookies = cookieJar ?? InAppWebViewCookieJar(),
       _httpClientFactory = httpClientFactory ?? HttpClient.new;

  static const String refreshCookieName = 'strivara_refresh_token';

  /// Mirrors backend `REFRESH_TOKEN_COOKIE_PATH` / `JWT_REFRESH_TOKEN_EXPIRE_DAYS`.
  static const int refreshMaxAgeDays = 30;

  final AuthSessionStore _sessionStore;
  final AppConfig _config;
  final DiagnosticsRecorder _diagnostics;
  final WebViewCookieJar _cookies;
  final HttpClient Function() _httpClientFactory;

  String get _cookiePath => '${_config.apiBasePath}/auth';

  /// Web refresh + cookie seed + bootstrap tokens for the home WebView.
  ///
  /// Call before creating/loading the WebView after native login. Returns
  /// `null` when there is no session or the web refresh fails (cookie-only
  /// fallback still runs when a refresh token exists).
  ///
  /// Does **not** call [WebViewCookieJar.flush] — flush can hang before a
  /// WebView exists; the home screen opens the URL regardless.
  Future<NativeWebBootstrap?> bootstrapWebSession() async {
    final session = await _sessionStore.readSession();
    if (session == null || session.refreshToken.isEmpty) {
      await clearWebViewSession(origin: session?.origin);
      return null;
    }

    final boot = await _refreshAsWebClient(session);
    final refreshForCookie = boot?.$2 ?? session.refreshToken;
    await _setRefreshCookie(
      origin: session.origin,
      refreshToken: refreshForCookie,
      maxAgeSeconds: boot?.$1.refreshTokenExpiresIn,
    );

    final verified = await _cookies.readRefreshCookie(
      url: _cookieUrl(session.origin),
      name: refreshCookieName,
    );
    _diagnostics.recordBreadcrumbSync(
      DiagnosticsEvents.webviewSessionCookieSynced,
      details: {
        'has_token': true,
        'verified': verified == refreshForCookie,
        'bootstrap': boot != null,
      },
    );
    return boot?.$1;
  }

  /// Writes the native refresh token into the WebView cookie jar.
  ///
  /// Prefer [bootstrapWebSession] before the first WebView load; this remains
  /// for login/refresh hooks that only need cookie sync.
  ///
  /// [maxAgeSeconds] slides cookie lifetime (from `refresh_token_expires_in`
  /// when known); otherwise falls back to [refreshMaxAgeDays].
  Future<void> syncNativeSessionToWebView({int? maxAgeSeconds}) async {
    final session = await _sessionStore.readSession();
    if (session == null || session.refreshToken.isEmpty) {
      await clearWebViewSession(origin: session?.origin);
      return;
    }
    await _setRefreshCookie(
      origin: session.origin,
      refreshToken: session.refreshToken,
      maxAgeSeconds: maxAgeSeconds,
    );
    _diagnostics.recordBreadcrumbSync(
      DiagnosticsEvents.webviewSessionCookieSynced,
      details: {'has_token': true},
    );
  }

  /// Reads the WebView refresh cookie back into native storage when the SPA
  /// rotated it (web `/auth/refresh`).
  Future<void> syncWebViewSessionToNative({required String origin}) async {
    final session = await _sessionStore.readSession();
    if (session == null) return;
    if (!_sameOrigin(session.origin, origin)) return;

    final value = await _cookies.readRefreshCookie(
      url: _cookieUrl(origin),
      name: refreshCookieName,
    );
    if (value == null || value.isEmpty || value == session.refreshToken) {
      return;
    }

    final remaining = session.accessTokenExpiresAt
        .difference(DateTime.now().toUtc())
        .inSeconds;
    await _sessionStore.replaceSessionIfCurrent(
      expected: session,
      accessToken: session.accessToken,
      refreshToken: value,
      sessionId: session.sessionId,
      expiresInSeconds: remaining > 0 ? remaining : 60,
    );
    _diagnostics.recordBreadcrumbSync(
      DiagnosticsEvents.webviewSessionCookieImported,
    );
  }

  /// Removes the WebView refresh cookie (native logout / guest mode).
  Future<void> clearWebViewSession({String? origin}) async {
    final resolved = origin ?? (await _sessionStore.readSession())?.origin;
    if (resolved == null || resolved.isEmpty) return;
    await _cookies.deleteRefreshCookie(
      url: _cookieUrl(resolved),
      name: refreshCookieName,
      path: _cookiePath,
    );
    // Legacy root-path cookie from older server builds.
    await _cookies.deleteRefreshCookie(
      url: WebUri(resolved),
      name: refreshCookieName,
      path: '/',
    );
    _diagnostics.recordBreadcrumbSync(
      DiagnosticsEvents.webviewSessionCookieCleared,
    );
  }

  /// `POST /auth/refresh` as a web client so we get CSRF + Set-Cookie.
  ///
  /// Returns `(bootstrap, rotatedRefreshToken)` on success.
  Future<(NativeWebBootstrap, String)?> _refreshAsWebClient(
    AuthSession session,
  ) async {
    final origin = session.origin.endsWith('/')
        ? session.origin.substring(0, session.origin.length - 1)
        : session.origin;
    final uri = Uri.parse('$origin${_config.apiBasePath}/auth/refresh');
    final client = _httpClientFactory();
    client.connectionTimeout = const Duration(seconds: 5);
    try {
      final request = await client.postUrl(uri).timeout(const Duration(seconds: 5));
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      request.headers.set('X-Client-Type', 'web');
      request.headers.set(
        HttpHeaders.cookieHeader,
        '$refreshCookieName=${session.refreshToken}',
      );
      request.followRedirects = false;
      final response = await request.close().timeout(const Duration(seconds: 5));
      final body = await response
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 5));
      if (response.statusCode != 200) {
        _diagnostics.recordBreadcrumbSync(
          DiagnosticsEvents.webviewSessionBootstrapFailed,
          details: {'status': response.statusCode},
        );
        return null;
      }

      final decoded = jsonDecode(body);
      if (decoded is! Map) {
        _diagnostics.recordBreadcrumbSync(
          DiagnosticsEvents.webviewSessionBootstrapFailed,
          details: {'reason': 'invalid_json'},
        );
        return null;
      }
      final data = Map<String, dynamic>.from(decoded);
      final access = data['access_token'] as String?;
      final csrf = data['csrf_token'] as String?;
      final sessionId = data['session_id'] as String? ?? session.sessionId;
      final expiresIn = (data['expires_in'] as num?)?.toInt() ?? 900;
      final refreshExpiresIn =
          (data['refresh_token_expires_in'] as num?)?.toInt() ??
          refreshMaxAgeDays * 24 * 60 * 60;
      if (access == null ||
          access.isEmpty ||
          csrf == null ||
          csrf.isEmpty) {
        _diagnostics.recordBreadcrumbSync(
          DiagnosticsEvents.webviewSessionBootstrapFailed,
          details: {'reason': 'missing_tokens'},
        );
        return null;
      }

      final rotated =
          _parseRefreshFromSetCookie(response.headers[HttpHeaders.setCookieHeader]) ??
          session.refreshToken;

      // Same revision CAS as Bearer refresh: a concurrent AuthService refresh
      // that already rotated must win. Never clear the store on failure here —
      // a 401 on this path only means our snapshot is stale, not that the user
      // signed out (AuthService used to wipe by profileId and drop the login).
      await _sessionStore.replaceSessionIfCurrent(
        expected: session,
        accessToken: access,
        refreshToken: rotated,
        sessionId: sessionId,
        expiresInSeconds: expiresIn,
      );

      final boot = NativeWebBootstrap(
        accessToken: access,
        csrfToken: csrf,
        sessionId: sessionId,
        expiresIn: expiresIn,
        refreshTokenExpiresIn: refreshExpiresIn,
      );
      _diagnostics.recordBreadcrumbSync(
        DiagnosticsEvents.webviewSessionBootstrapOk,
      );
      return (boot, rotated);
    } catch (error) {
      _diagnostics.recordBreadcrumbSync(
        DiagnosticsEvents.webviewSessionBootstrapFailed,
        details: {'type': error.runtimeType.toString()},
      );
      return null;
    } finally {
      client.close(force: true);
    }
  }

  Future<void> _setRefreshCookie({
    required String origin,
    required String refreshToken,
    int? maxAgeSeconds,
  }) async {
    final uri = Uri.parse(origin);
    final secure = uri.scheme == 'https';
    final maxAge =
        (maxAgeSeconds != null && maxAgeSeconds > 0)
            ? maxAgeSeconds
            : refreshMaxAgeDays * 24 * 60 * 60;
    final expires = DateTime.now()
        .toUtc()
        .add(Duration(seconds: maxAge))
        .millisecondsSinceEpoch;
    final domain = _cookieDomain(uri);

    // Canonical server path.
    await _cookies.setRefreshCookie(
      url: _cookieUrl(origin),
      name: refreshCookieName,
      value: refreshToken,
      path: _cookiePath,
      expiresDate: expires,
      maxAge: maxAge,
      isSecure: secure,
      domain: domain,
    );
    // Belt-and-suspenders root path (legacy + some WebView path quirks).
    await _cookies.setRefreshCookie(
      url: WebUri(origin.endsWith('/') ? origin.substring(0, origin.length - 1) : origin),
      name: refreshCookieName,
      value: refreshToken,
      path: '/',
      expiresDate: expires,
      maxAge: maxAge,
      isSecure: secure,
      domain: domain,
    );
  }

  /// Last non-cleared `strivara_refresh_token` value from Set-Cookie headers.
  String? _parseRefreshFromSetCookie(List<String>? headers) {
    if (headers == null || headers.isEmpty) return null;
    String? last;
    for (final header in headers) {
      // Each header may contain one cookie; HttpClient may also fold multiples.
      for (final raw in _splitSetCookieHeaders(header)) {
        final nameEq = raw.indexOf('=');
        if (nameEq <= 0) continue;
        final name = raw.substring(0, nameEq).trim();
        if (name.toLowerCase() != refreshCookieName) continue;
        final rest = raw.substring(nameEq + 1);
        final semi = rest.indexOf(';');
        final value = (semi < 0 ? rest : rest.substring(0, semi)).trim();
        final attrs = semi < 0 ? '' : rest.substring(semi + 1).toLowerCase();
        if (value.isEmpty || value.toLowerCase() == 'deleted') continue;
        if (RegExp(r'max-age\s*=\s*0\b').hasMatch(attrs)) continue;
        last = value;
      }
    }
    return last;
  }

  /// Splits a Set-Cookie header list entry without breaking `Expires=...,`.
  List<String> _splitSetCookieHeaders(String header) {
    // Prefer treating each HttpClient list element as one cookie. If the
    // server folded clears+set with commas, split on `,` only when the next
    // token looks like `name=`.
    final parts = <String>[];
    final buffer = StringBuffer();
    for (final piece in header.split(',')) {
      final trimmed = piece.trim();
      if (buffer.isEmpty) {
        buffer.write(trimmed);
        continue;
      }
      if (RegExp(r'^[A-Za-z0-9_\-]+=').hasMatch(trimmed)) {
        parts.add(buffer.toString());
        buffer
          ..clear()
          ..write(trimmed);
      } else {
        buffer.write(',$piece');
      }
    }
    if (buffer.isNotEmpty) {
      parts.add(buffer.toString());
    }
    return parts;
  }

  WebUri _cookieUrl(String origin) {
    final base = origin.endsWith('/')
        ? origin.substring(0, origin.length - 1)
        : origin;
    return WebUri('$base$_cookiePath/refresh');
  }

  String? _cookieDomain(Uri uri) {
    final host = uri.host;
    if (host.isEmpty) return null;
    // Host-only cookie for IPs / localhost — setting Domain breaks them.
    if (host == 'localhost' || InternetAddress.tryParse(host) != null) {
      return null;
    }
    return host;
  }

  bool _sameOrigin(String a, String b) {
    try {
      return Uri.parse(a).origin == Uri.parse(b).origin;
    } catch (_) {
      return a == b;
    }
  }
}
