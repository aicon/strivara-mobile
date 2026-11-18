import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strivara/core/config/app_config.dart';
import 'package:strivara/core/services/auth_session_store.dart';
import 'package:strivara/core/services/secure_storage_service.dart';
import 'package:strivara/features/webview/webview_session_bridge.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
  });

  test('cookie constants match server web refresh cookie', () {
    expect(WebViewSessionBridge.refreshCookieName, 'strivara_refresh_token');
    expect(WebViewSessionBridge.refreshMaxAgeDays, 7);
    expect('${AppConfig.defaults.apiBasePath}/auth', '/api/v1/auth');
  });

  test('syncNativeSessionToWebView writes refresh cookie', () async {
    final store = AuthSessionStore(
      storage: SecureStorageService(),
      config: AppConfig.defaults,
    );
    await store.saveSession(
      origin: 'https://strivara.example',
      accessToken: 'access-1',
      refreshToken: 'refresh-native',
      sessionId: 'sid-1',
      expiresInSeconds: 3600,
      username: 'dak',
      accountId: '1',
    );
    final jar = _MemoryCookieJar();
    final bridge = WebViewSessionBridge(
      sessionStore: store,
      config: AppConfig.defaults,
      cookieJar: jar,
      httpClientFactory: () => throw StateError('no http'),
    );

    await bridge.syncNativeSessionToWebView();

    expect(jar.values[WebViewSessionBridge.refreshCookieName], 'refresh-native');
    expect(jar.paths, containsAll(['/api/v1/auth', '/']));
    expect(jar.lastSecure, isTrue);
  });

  test('syncWebViewSessionToNative imports rotated cookie', () async {
    final store = AuthSessionStore(
      storage: SecureStorageService(),
      config: AppConfig.defaults,
    );
    await store.saveSession(
      origin: 'https://strivara.example',
      accessToken: 'access-1',
      refreshToken: 'refresh-old',
      sessionId: 'sid-1',
      expiresInSeconds: 3600,
      username: 'dak',
      accountId: '1',
    );
    final jar = _MemoryCookieJar()
      ..values[WebViewSessionBridge.refreshCookieName] = 'refresh-new';
    final bridge = WebViewSessionBridge(
      sessionStore: store,
      config: AppConfig.defaults,
      cookieJar: jar,
      httpClientFactory: () => throw StateError('no http'),
    );

    await bridge.syncWebViewSessionToNative(origin: 'https://strivara.example');

    final session = await store.readSession();
    expect(session?.refreshToken, 'refresh-new');
  });

  test('clearWebViewSession deletes auth and legacy cookies', () async {
    final jar = _MemoryCookieJar()
      ..values[WebViewSessionBridge.refreshCookieName] = 'refresh-x';
    final bridge = WebViewSessionBridge(
      sessionStore: AuthSessionStore(
        storage: SecureStorageService(),
        config: AppConfig.defaults,
      ),
      config: AppConfig.defaults,
      cookieJar: jar,
      httpClientFactory: () => throw StateError('no http'),
    );

    await bridge.clearWebViewSession(origin: 'https://strivara.example');

    expect(jar.values.containsKey(WebViewSessionBridge.refreshCookieName), isFalse);
    expect(jar.deletedPaths, containsAll(['/api/v1/auth', '/']));
  });

  test('bootstrapWebSession returns tokens and seeds cookie', () async {
    final store = AuthSessionStore(
      storage: SecureStorageService(),
      config: AppConfig.defaults,
    );
    await store.saveSession(
      origin: 'https://strivara.example',
      accessToken: 'access-old',
      refreshToken: 'refresh-native',
      sessionId: 'sid-1',
      expiresInSeconds: 3600,
      username: 'dak',
      accountId: '1',
    );
    final jar = _MemoryCookieJar();
    final bridge = WebViewSessionBridge(
      sessionStore: store,
      config: AppConfig.defaults,
      cookieJar: jar,
      httpClientFactory: () => _FakeBootstrapHttpClient(
        statusCode: 200,
        body: jsonEncode({
          'access_token': 'access-web',
          'csrf_token': 'csrf-web',
          'session_id': 'sid-1',
          'token_type': 'bearer',
          'expires_in': 900,
          'refresh_token_expires_in': 604800,
        }),
        setCookie:
            'strivara_refresh_token=refresh-rotated; Path=/api/v1/auth; HttpOnly; SameSite=Strict',
      ),
    );

    final boot = await bridge.bootstrapWebSession();

    expect(boot, isNotNull);
    expect(boot!.accessToken, 'access-web');
    expect(boot.csrfToken, 'csrf-web');
    expect(jar.values[WebViewSessionBridge.refreshCookieName], 'refresh-rotated');
    final session = await store.readSession();
    expect(session?.refreshToken, 'refresh-rotated');
    expect(session?.accessToken, 'access-web');
    expect(boot.toUserScriptSource(), contains('__strivaraNativeBootstrap'));
    expect(boot.toUserScriptSource(), contains(r'\/auth\/refresh'));
  });

  test('NativeWebBootstrap user script short-circuits refresh URL', () {
    final script = const NativeWebBootstrap(
      accessToken: 'a',
      csrfToken: 'c',
      sessionId: 's',
      expiresIn: 1,
      refreshTokenExpiresIn: 2,
    ).toUserScriptSource();
    expect(script, contains('window.fetch'));
    expect(script, contains('access_token'));
  });
}

class _MemoryCookieJar implements WebViewCookieJar {
  final Map<String, String> values = {};
  final List<String> deletedPaths = [];
  final List<String> paths = [];
  bool? lastSecure;
  var flushed = false;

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
    values[name] = value;
    paths.add(path);
    lastSecure = isSecure;
  }

  @override
  Future<String?> readRefreshCookie({
    required WebUri url,
    required String name,
  }) async => values[name];

  @override
  Future<void> deleteRefreshCookie({
    required WebUri url,
    required String name,
    required String path,
  }) async {
    values.remove(name);
    deletedPaths.add(path);
  }

  @override
  Future<void> flush() async {
    flushed = true;
  }
}

/// Minimal HttpClient stand-in for bootstrap refresh.
class _FakeBootstrapHttpClient implements HttpClient {
  _FakeBootstrapHttpClient({
    required this.statusCode,
    required this.body,
    this.setCookie,
  });

  final int statusCode;
  final String body;
  final String? setCookie;

  @override
  Duration? connectionTimeout;

  @override
  Future<HttpClientRequest> postUrl(Uri url) async =>
      _FakeRequest(statusCode: statusCode, body: body, setCookie: setCookie);

  @override
  void close({bool force = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeRequest implements HttpClientRequest {
  _FakeRequest({
    required this.statusCode,
    required this.body,
    this.setCookie,
  });

  final int statusCode;
  final String body;
  final String? setCookie;
  @override
  final HttpHeaders headers = _FakeHeaders();

  @override
  bool followRedirects = true;

  @override
  Future<HttpClientResponse> close() async => _FakeResponse(
        statusCode: statusCode,
        body: body,
        setCookie: setCookie,
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeResponse extends Stream<List<int>> implements HttpClientResponse {
  _FakeResponse({
    required this.statusCode,
    required String body,
    String? setCookie,
  }) : _bytes = utf8.encode(body),
       headers = _FakeHeaders() {
    if (setCookie != null) {
      headers.set(HttpHeaders.setCookieHeader, setCookie);
    }
  }

  final List<int> _bytes;

  @override
  final int statusCode;

  @override
  final HttpHeaders headers;

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return Stream<List<int>>.fromIterable([_bytes]).listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHeaders implements HttpHeaders {
  final Map<String, List<String>> _map = {};

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {
    _map[name.toLowerCase()] = [value.toString()];
  }

  @override
  List<String>? operator [](String name) => _map[name.toLowerCase()];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
