import 'package:material_ui/material_ui.dart';

import 'package:strivara/core/theme/app_theme_tokens.dart';

/// Map configuration constants
class MapConstants {
  /// Fallback map center only when no live GPS fix and no recorded route is
  /// available. Live location and activity track points always take precedence.
  /// Budapest Clark Ádám tér / Hungary road-network "0" km stone.
  static const double defaultLatitude = 47.4979;
  static const double defaultLongitude = 19.0402;

  // Zoom levels
  static const double defaultZoom = 13.0;
  static const double initialLoadZoom = 15.0;
  static const double minZoom = 3.0;
  static const double maxZoom = 18.0;

  // User agent
  static const String userAgent = 'com.aicon.strivara';

  // Default tile server URL
  static const String defaultTileServerUrl =
      'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
}

/// Location marker visual constants
class LocationMarkerConstants {
  // Marker dimensions
  static const double markerSize = 40.0;
  static const double dotRadius = 8.0; // markerSize / 5
  static const double borderWidth = 3.0;

  // Directional cone dimensions (relative to radius)
  static const double coneWidthMultiplier = 2.5;
  static const double coneHeightMultiplier = 4.5;
  static const double coneArcRadiusMultiplier = 5.0;

  // Colors
  static const Color activityBlue = AppThemeTokens.primarySeed;
  static const double coneOpacity = 0.3;

  // Floating map controls
  static const double buttonSize = 56.0;
  static const double buttonOuterPadding = 16.0;
}

/// Activity route visual constants
class ActivityRouteConstants {
  static const double strokeWidth = 5.0;
}
