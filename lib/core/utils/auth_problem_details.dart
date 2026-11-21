import 'dart:convert';

/// Helpers for RFC 9457 Problem Details from the Strivara auth API.
///
/// Machine codes live only in `type: urn:strivara:error:{slug}` (kebab-case).
/// There is no separate `error_code` JSON field.
class AuthProblemDetails {
  AuthProblemDetails._();

  static const _urnPrefix = 'urn:strivara:error:';

  /// Session-level slugs that authorize wiping the local native session.
  static const sessionInvalidSlugs = {
    'session-not-found',
    'session-revoked',
    'refresh-token-invalid',
  };

  /// Extracts the kebab slug from a Problem Details `type` URN, or `null`.
  static String? slugFromType(Object? type) {
    if (type is! String) return null;
    final trimmed = type.trim();
    if (!trimmed.startsWith(_urnPrefix)) return null;
    final slug = trimmed.substring(_urnPrefix.length).trim();
    return slug.isEmpty ? null : slug;
  }

  /// Parses the slug from a response body, or `null` if not Problem Details JSON.
  static String? slugFromBody(String? body) {
    if (body == null || body.trim().isEmpty) return null;
    try {
      final decoded = json.decode(body);
      if (decoded is! Map) return null;
      return slugFromType(decoded['type']);
    } catch (_) {
      return null;
    }
  }

  /// Whether a 401/403 response should clear the native session store.
  static bool shouldWipeNativeSession({
    required int statusCode,
    String? body,
  }) {
    if (statusCode != 401 && statusCode != 403) return false;
    final slug = slugFromBody(body);
    if (slug == null) return false;
    return sessionInvalidSlugs.contains(slug);
  }

  static bool isAccessTokenExpired(String? body) =>
      slugFromBody(body) == 'access-token-expired';
}
