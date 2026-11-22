import 'dart:convert';

/// Spoken GPS and heart-rate connection cues. Each edge is its own switch.
///
/// Defaults are off. Only the heart-rate strap is in scope; power and cadence
/// are not represented here.
class ConnectionCueSettings {
  const ConnectionCueSettings({
    this.gpsLost = false,
    this.gpsFound = false,
    this.heartRateLost = false,
    this.heartRateFound = false,
  });

  final bool gpsLost;
  final bool gpsFound;
  final bool heartRateLost;
  final bool heartRateFound;

  ConnectionCueSettings copyWith({
    bool? gpsLost,
    bool? gpsFound,
    bool? heartRateLost,
    bool? heartRateFound,
  }) {
    return ConnectionCueSettings(
      gpsLost: gpsLost ?? this.gpsLost,
      gpsFound: gpsFound ?? this.gpsFound,
      heartRateLost: heartRateLost ?? this.heartRateLost,
      heartRateFound: heartRateFound ?? this.heartRateFound,
    );
  }

  String toJsonString() {
    return jsonEncode({
      'gpsLost': gpsLost,
      'gpsFound': gpsFound,
      'heartRateLost': heartRateLost,
      'heartRateFound': heartRateFound,
    });
  }

  factory ConnectionCueSettings.fromJsonString(String? source) {
    if (source == null || source.isEmpty) {
      return const ConnectionCueSettings();
    }
    try {
      final decoded = jsonDecode(source);
      if (decoded is! Map) {
        return const ConnectionCueSettings();
      }
      return ConnectionCueSettings(
        gpsLost: decoded['gpsLost'] == true,
        gpsFound: decoded['gpsFound'] == true,
        heartRateLost: decoded['heartRateLost'] == true,
        heartRateFound: decoded['heartRateFound'] == true,
      );
    } on FormatException {
      return const ConnectionCueSettings();
    }
  }
}
