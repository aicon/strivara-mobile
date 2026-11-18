import 'package:material_ui/material_ui.dart';

/// Raw design tokens for the Strivara brand & UX guidelines.
///
/// This is the single source of truth for brand colors, radii and border
/// widths. Never hardcode hex values in widgets — reference these tokens or,
/// preferably, the resolved `Theme.of(context)` roles and the `BrandColors`
/// theme extension.
class AppThemeTokens {
  const AppThemeTokens._();

  // --- Brand: ocean / cyan ----------------------------------------------
  static const brandLight = Color(0xFFCAF0F8);
  static const brand = Color(0xFF0096C7);
  static const brandMid = Color(0xFF0077B6);
  static const brandDark = Color(0xFF023E8A);
  static const brandDarkForeground = Color(0xFF00B4D8);
  static const brandDarkSurface = Color(0xFF070B19);

  /// Seed used to derive the harmonious Material color scheme.
  static const primarySeed = brand;

  // --- Semantic accents (identical in light & dark) ----------------------
  static const effort = Color(0xFFEF9F27);
  static const hr = Color(0xFFE24B4A);
  static const info = Color(0xFF00B4D8);
  static const goal = Color(0xFF639922);

  // --- Neutrals (light) --------------------------------------------------
  static const lightBackground = Color(0xFFF0F7FA);
  static const lightCard = Color(0xFFFFFFFF);
  static const ink = Color(0xFF2C2C2A);
  static const lightMutedForeground = Color(0xFF888780);

  // --- Neutrals (dark) ---------------------------------------------------
  static const darkBackground = Color(0xFF070B19);
  static const darkCard = Color(0xFF12182A);
  static const darkForeground = Color(0xFFF4F4F5);
  static const darkMutedForeground = Color(0xFFA1A1AA);

  // Kept for backwards compatibility with existing scaffold wiring.
  static const lightSurface = lightBackground;
  static const darkSurface = darkBackground;

  // --- Destructive -------------------------------------------------------
  static const destructive = hr;

  // --- Hairline borders (no shadows on cards) ----------------------------
  static const hairlineLight = Color(0x14000000); // rgba(0,0,0,0.08)
  static const hairlineDark = Color(0x14FFFFFF); // rgba(255,255,255,0.08)

  // --- Activity badge colors ---------------------------------------------
  static const activityRunningBg = Color(0xFFFBE9E8);
  static const activityRunningText = Color(0xFFB42318);
  static const activityCyclingBg = Color(0xFFE9F4DC);
  static const activityCyclingText = Color(0xFF466E15);
  static const activitySwimmingBg = Color(0xFFE6F1FB);
  static const activitySwimmingText = Color(0xFF185FA5);
  static const activityHikingBg = Color(0xFFFAEEDA);
  static const activityHikingText = Color(0xFF854F0B);
  static const activityOtherBg = Color(0xFFF1EFE8);
  static const activityOtherText = Color(0xFF5F5E5A);

  // --- Radii -------------------------------------------------------------
  static const double radiusCard = 12.0;
  static const double radiusInput = 8.0;
  static const double radiusBadge = 20.0;

  // --- Borders -----------------------------------------------------------
  static const double focusedBorderWidth = 2.0;
  static const double hairlineWidth = 1.0;

  // --- Typography roles (shared by Material & Cupertino) -----------------
  static const double fontSizeDisplay = 44.0;
  static const double fontSizePageTitle = 26.0;
  static const double fontSizeCardHeading = 22.0;
  static const double fontSizeSection = 18.0;
  static const double fontSizeItem = 15.0;
  static const double fontSizeBody = 14.0;
  static const double fontSizeHint = 13.0;
  static const double fontSizeCaption = 11.0;
}
