import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:strivara/features/webview/home_web_session_prep.dart';
import 'package:strivara/features/webview/webview_session_bridge.dart';

void main() {
  test('prepare returns bootstrap when it completes in time', () async {
    const boot = NativeWebBootstrap(
      accessToken: 'a',
      csrfToken: 'c',
      sessionId: 's',
      expiresIn: 900,
      refreshTokenExpiresIn: 604800,
    );
    var synced = false;

    final result = await HomeWebSessionPrep.prepare(
      bootstrap: () async => boot,
      syncCookies: () async {
        synced = true;
      },
      timeout: const Duration(seconds: 1),
    );

    expect(result, same(boot));
    expect(synced, isFalse);
  });

  test('prepare returns null and syncs cookies when bootstrap hangs', () async {
    var synced = false;

    final result = await HomeWebSessionPrep.prepare(
      bootstrap: () => Completer<NativeWebBootstrap?>().future,
      syncCookies: () async {
        synced = true;
      },
      timeout: const Duration(milliseconds: 50),
    );

    expect(result, isNull);
    expect(synced, isTrue);
  });

  test('prepare returns null when bootstrap throws', () async {
    var synced = false;

    final result = await HomeWebSessionPrep.prepare(
      bootstrap: () async => throw StateError('network'),
      syncCookies: () async {
        synced = true;
      },
    );

    expect(result, isNull);
    expect(synced, isTrue);
  });

  test('prepare still finishes when cookie sync also hangs', () async {
    final result = await HomeWebSessionPrep.prepare(
      bootstrap: () => Completer<NativeWebBootstrap?>().future,
      syncCookies: () => Completer<void>().future,
      timeout: const Duration(milliseconds: 40),
    );

    expect(result, isNull);
  });
}
