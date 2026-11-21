import 'package:flutter_test/flutter_test.dart';
import 'package:strivara/core/utils/auth_problem_details.dart';

void main() {
  group('AuthProblemDetails', () {
    test('slugFromType strips the URN prefix', () {
      expect(
        AuthProblemDetails.slugFromType('urn:strivara:error:session-revoked'),
        'session-revoked',
      );
      expect(AuthProblemDetails.slugFromType('not-a-urn'), isNull);
      expect(AuthProblemDetails.slugFromType(null), isNull);
    });

    test('shouldWipeNativeSession only for known session-invalid slugs', () {
      expect(
        AuthProblemDetails.shouldWipeNativeSession(
          statusCode: 401,
          body:
              '{"type":"urn:strivara:error:session-not-found","title":"Gone"}',
        ),
        isTrue,
      );
      expect(
        AuthProblemDetails.shouldWipeNativeSession(
          statusCode: 403,
          body:
              '{"type":"urn:strivara:error:refresh-token-invalid","title":"Bad"}',
        ),
        isTrue,
      );
      expect(
        AuthProblemDetails.shouldWipeNativeSession(
          statusCode: 401,
          body:
              '{"type":"urn:strivara:error:access-token-expired","title":"Expired"}',
        ),
        isFalse,
      );
      expect(
        AuthProblemDetails.shouldWipeNativeSession(
          statusCode: 401,
          body: '{"detail":"Expired"}',
        ),
        isFalse,
      );
      expect(
        AuthProblemDetails.shouldWipeNativeSession(
          statusCode: 500,
          body:
              '{"type":"urn:strivara:error:session-revoked","title":"Gone"}',
        ),
        isFalse,
      );
    });

    test('isAccessTokenExpired detects the slug', () {
      expect(
        AuthProblemDetails.isAccessTokenExpired(
          '{"type":"urn:strivara:error:access-token-expired"}',
        ),
        isTrue,
      );
      expect(
        AuthProblemDetails.isAccessTokenExpired(
          '{"type":"urn:strivara:error:session-revoked"}',
        ),
        isFalse,
      );
    });
  });
}
