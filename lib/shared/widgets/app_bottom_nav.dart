import 'package:material_ui/material_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:strivara/core/navigation/app_routes.dart';
import 'package:strivara/core/navigation/app_tab_controller.dart';
import 'package:strivara/core/services/app_scope.dart';
import 'package:strivara/l10n/app_localizations.dart';
import 'package:strivara/features/map/screens/map_screen.dart';
import 'package:strivara/features/settings/screens/settings_screen.dart';
import 'package:strivara/features/webview/strivara_home_screen.dart';
import 'package:strivara/shared/adaptive/adaptive.dart';

class AppBottomNav extends StatelessWidget {
  const AppBottomNav({
    super.key,
    this.onLogout,
    this.onNativeWebViewLogout,
    this.isGuest = false,
    this.onSignIn,
    this.tabController,
  });

  final VoidCallback? onLogout;

  /// SPA bridge logout: AuthService.logout + guest transition.
  final Future<void> Function()? onNativeWebViewLogout;

  /// Whether the app is running in local-only guest mode (no server session).
  final bool isGuest;

  /// Invoked from Settings when a guest wants to connect a server / sign in.
  final VoidCallback? onSignIn;

  /// Optional external tab driver (home widget → Map).
  final AppTabController? tabController;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final tabs =
        tabController ?? AppScope.servicesOf(context).appTabController;

    return AdaptiveBottomNavigation(
      initialIndex: tabs.index,
      tabController: tabs,
      tabs: [
        AdaptiveTab(
          routeName: AppRoutes.strivara,
          label: l10n.strivaraTab,
          materialIcon: Icons.home,
          cupertinoIcon: CupertinoIcons.house_fill,
          builder: (context) => StrivaraHomeScreen(
            // Remount when session mode flips so the WebView re-reads the
            // server URL after first login without an app restart.
            key: ValueKey<bool>(isGuest),
            isGuest: isGuest,
            onSignIn: onSignIn,
            onLogout: onNativeWebViewLogout,
          ),
        ),
        AdaptiveTab(
          routeName: AppRoutes.map,
          label: l10n.mapTab,
          materialIcon: Icons.map,
          cupertinoIcon: CupertinoIcons.map,
          builder: (context) => const MapScreen(),
        ),
        AdaptiveTab(
          routeName: AppRoutes.settings,
          label: l10n.settingsTab,
          materialIcon: Icons.settings,
          cupertinoIcon: CupertinoIcons.settings,
          builder: (context) => SettingsScreen(
            onLogout: onLogout,
            isGuest: isGuest,
            onSignIn: onSignIn,
          ),
        ),
      ],
    );
  }
}
