import 'dart:async';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strivara/core/models/app_exception.dart';
import 'package:strivara/core/services/auth_service.dart';
import 'package:strivara/core/services/auth_session_store.dart';
import 'package:strivara/core/services/secure_storage_service.dart';
import 'package:strivara/features/auth/controllers/auth_session_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
  });

  group('AuthSessionController', () {
    test(
      'starts in guest mode when the stored session is unreadable',
      () async {
        final controller = AuthSessionController(
          authService: _FakeAuthService(throws: true),
        );

        await controller.initialize();

        expect(controller.isGuest, isTrue);
        expect(controller.isLoading, isFalse);
        expect(controller.sessionUnreadable, isTrue);
        controller.dispose();
      },
    );

    test(
      'unreadable launch immediately retries via revalidate',
      () async {
        final service = _FakeAuthService(throws: true);
        final controller = AuthSessionController(authService: service);

        await controller.initialize();
        await pumpEventQueue();

        expect(service.isAuthenticatedCalls, greaterThan(0));
        expect(controller.isGuest, isTrue);
        controller.dispose();
      },
    );

    test(
      'revalidate during loading is deferred until initialize finishes',
      () async {
        final service = _FakeAuthService(authenticated: true, hangHasStored: true);
        final controller = AuthSessionController(authService: service);
        final init = controller.initialize();
        await controller.revalidate(); // while still loading
        expect(service.isAuthenticatedCalls, 0);

        service.hangHasStored = false;
        service.hasStoredCompleter.complete(true);
        await init;
        await pumpEventQueue();

        expect(controller.isAuthenticated, isTrue);
        expect(service.isAuthenticatedCalls, greaterThan(0));
        controller.dispose();
      },
    );

    test(
      'resume promotes to authenticated once the session is readable',
      () async {
        final service = _FakeAuthService(throws: true);
        final controller = AuthSessionController(authService: service);
        await controller.initialize();
        await pumpEventQueue();
        expect(controller.isGuest, isTrue);

        service.throws = false;
        service.authenticated = true;
        await controller.revalidate();

        expect(controller.isAuthenticated, isTrue);
        controller.dispose();
      },
    );

    test('resume leaves a genuine guest untouched', () async {
      final service = _FakeAuthService(authenticated: false);
      final controller = AuthSessionController(authService: service);
      await controller.initialize();

      service.authenticated = true;
      await controller.revalidate();

      expect(controller.isGuest, isTrue);
      controller.dispose();
    });

    test(
      'presence hint without readable Keystore marks unreadable, not silent guest',
      () async {
        final service = _FakeAuthService(
          authenticated: false,
          presenceHint: true,
        );
        final controller = AuthSessionController(authService: service);

        await controller.initialize();

        expect(controller.isGuest, isTrue);
        expect(controller.sessionUnreadable, isTrue);
        await pumpEventQueue();
        expect(service.isAuthenticatedCalls, greaterThan(0));
        controller.dispose();
      },
    );

    test('initializes from stored auth state', () async {
      final storage = SecureStorageService();
      await AuthSessionStore(storage: storage).saveSession(
        origin: 'https://example.test',
        accessToken: 'access-1',
        refreshToken: 'refresh-1',
        sessionId: 'session-1',
        accountId: '42',
        expiresInSeconds: 3600,
      );
      final controller = AuthSessionController(
        authService: AuthService(storage: storage),
      );

      await controller.initialize();

      expect(controller.isLoading, isFalse);
      expect(controller.isAuthenticated, isTrue);
      expect(controller.mode, SessionMode.authenticated);
      controller.dispose();
    });

    test(
      'launch does not wait for the server to confirm the session',
      () async {
        final service = _FakeAuthService(authenticated: true, hang: true);
        final controller = AuthSessionController(authService: service);

        await controller.initialize();

        expect(controller.isAuthenticated, isTrue);
        controller.dispose();
      },
    );

    test(
      'launch revalidation drops to guest when the server rejects',
      () async {
        final service = _FakeAuthService(
          authenticated: true,
          rejectOnConfirm: true,
        );
        final controller = AuthSessionController(authService: service);

        await controller.initialize();
        expect(controller.isAuthenticated, isTrue);
        await Future<void>.delayed(Duration.zero);

        expect(controller.isGuest, isTrue);
        controller.dispose();
      },
    );

    test('initializes into guest mode when there is no session', () async {
      final controller = AuthSessionController(
        authService: _FakeAuthService(authenticated: false),
      );

      await controller.initialize();

      // Local-first: the app starts on the map without a login gate.
      expect(controller.mode, SessionMode.guest);
      expect(controller.isGuest, isTrue);
      expect(controller.isAuthenticated, isFalse);
      controller.dispose();
    });

    test('continueAsGuest enters guest mode', () {
      final controller = AuthSessionController(
        authService: _FakeAuthService(authenticated: false),
      );

      controller.continueAsGuest();

      expect(controller.isGuest, isTrue);
      controller.dispose();
    });

    test('marks authenticated then drops back to guest', () {
      final controller = AuthSessionController(
        authService: AuthService(storage: SecureStorageService()),
      );

      controller.markAuthenticated();
      expect(controller.isAuthenticated, isTrue);
      expect(controller.isLoading, isFalse);

      controller.continueAsGuest();
      expect(controller.mode, SessionMode.guest);
      expect(controller.isAuthenticated, isFalse);
      expect(controller.isLoading, isFalse);
      controller.dispose();
    });

    group('revalidate', () {
      test('does nothing in guest mode', () async {
        final controller = AuthSessionController(
          authService: _FakeAuthService(authenticated: false),
        );
        controller.continueAsGuest();
        var notified = false;
        controller.addListener(() => notified = true);

        await controller.revalidate();

        expect(notified, isFalse);
        expect(controller.isGuest, isTrue);
        controller.dispose();
      });

      test('keeps authenticated state when session is still valid', () async {
        final controller = AuthSessionController(
          authService: _FakeAuthService(authenticated: true),
        );
        controller.markAuthenticated();
        var notified = false;
        controller.addListener(() => notified = true);

        await controller.revalidate();

        // State unchanged → no notification expected.
        expect(notified, isFalse);
        expect(controller.isAuthenticated, isTrue);
        controller.dispose();
      });

      test('keeps the current mode when the session cannot be read', () async {
        final controller = AuthSessionController(
          authService: _FakeAuthService(throws: true),
        );
        controller.markAuthenticated();

        await controller.revalidate();

        expect(controller.isAuthenticated, isTrue);
        controller.dispose();
      });

      test('drops to guest when the session expires on resume', () async {
        final controller = AuthSessionController(
          authService: _FakeAuthService(authenticated: false),
        );
        controller.markAuthenticated();
        var notified = false;
        controller.addListener(() => notified = true);

        await controller.revalidate();

        expect(notified, isTrue);
        expect(controller.isGuest, isTrue);
        expect(controller.isAuthenticated, isFalse);
        controller.dispose();
      });
    });
  });
}

class _FakeAuthService extends AuthService {
  _FakeAuthService({
    this.authenticated = false,
    this.throws = false,
    this.hang = false,
    this.rejectOnConfirm = false,
    this.hangHasStored = false,
    this.presenceHint = false,
  }) : super(
         storage: SecureStorageService(),
         sessionStore: AuthSessionStore(storage: SecureStorageService()),
       );

  bool authenticated;
  bool throws;
  bool hangHasStored;
  bool presenceHint;
  final Completer<bool> hasStoredCompleter = Completer<bool>();
  var isAuthenticatedCalls = 0;

  /// [isAuthenticated] (the server confirmation) never completes.
  final bool hang;

  /// The server confirmation reports the session as rejected.
  final bool rejectOnConfirm;

  @override
  Future<bool> hasStoredSession() async {
    if (hangHasStored) {
      return hasStoredCompleter.future;
    }
    if (throws) {
      throw const AppException(AppErrorCode.secureStorageReadFailed);
    }
    return authenticated;
  }

  @override
  Future<bool> hasSessionPresenceHint() async => presenceHint;

  @override
  Future<bool> isAuthenticated() async {
    isAuthenticatedCalls += 1;
    if (hang) {
      return Completer<bool>().future;
    }
    if (rejectOnConfirm) {
      return false;
    }
    if (throws) {
      throw const AppException(AppErrorCode.secureStorageReadFailed);
    }
    return authenticated;
  }
}
