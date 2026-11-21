import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:strivara/core/localization/app_locales.dart';
import 'package:strivara/core/theme/app_theme.dart';
import 'package:strivara/core/utils/platform_utils.dart';

class AdaptiveApp extends StatelessWidget {
  /// Hosts a single [home] widget (used by tests and simple, non-routed apps).
  const AdaptiveApp({
    super.key,
    required this.title,
    required this.home,
    this.locale,
  }) : routerConfig = null;

  /// Hosts a declarative [routerConfig] (e.g. a `GoRouter`) so the app gets
  /// auth-guarded, deep-link-ready navigation. Used by the production root.
  const AdaptiveApp.router({
    super.key,
    required this.title,
    required this.routerConfig,
    this.locale,
  }) : home = null;

  final String title;
  final Widget? home;
  final RouterConfig<Object>? routerConfig;

  /// The active locale, or `null` to follow the system locale. Resolved
  /// against [appSupportedLocales] via [appLocaleListResolution] by the
  /// underlying app widget, so any Portuguese variant maps to `pt-PT`.
  final Locale? locale;

  @override
  Widget build(BuildContext context) {
    final router = routerConfig;
    if (PlatformUtils.isApplePlatform) {
      Widget cupertinoBuilder(BuildContext context, Widget? child) {
        final brightness = MediaQuery.platformBrightnessOf(context);
        final isDark = brightness == Brightness.dark;
        return Theme(
          data: isDark ? AppTheme.darkTheme : AppTheme.lightTheme,
          child: CupertinoTheme(
            data: isDark
                ? AppTheme.cupertinoDarkTheme
                : AppTheme.cupertinoLightTheme,
            child: child!,
          ),
        );
      }

      if (router != null) {
        return CupertinoApp.router(
          title: title,
          theme: AppTheme.cupertinoLightTheme,
          builder: cupertinoBuilder,
          locale: locale,
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: appSupportedLocales,
          localeListResolutionCallback: appLocaleListResolution,
          routerConfig: router,
        );
      }

      return CupertinoApp(
        title: title,
        theme: AppTheme.cupertinoLightTheme,
        builder: cupertinoBuilder,
        locale: locale,
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: appSupportedLocales,
        localeListResolutionCallback: appLocaleListResolution,
        home: home,
      );
    }

    if (router != null) {
      return MaterialApp.router(
        title: title,
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: ThemeMode.system,
        builder: (context, child) => _SystemNavigationStyle(
          child: child ?? const SizedBox.shrink(),
        ),
        locale: locale,
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: appSupportedLocales,
        localeListResolutionCallback: appLocaleListResolution,
        routerConfig: router,
      );
    }

    return MaterialApp(
      title: title,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.system,
      builder: (context, child) => _SystemNavigationStyle(
        child: child ?? const SizedBox.shrink(),
      ),
      locale: locale,
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: appSupportedLocales,
      localeListResolutionCallback: appLocaleListResolution,
      home: home,
    );
  }
}

/// Applies the navigation-bar overlay from the active theme, including after
/// a system light/dark change. [AnnotatedRegion] covers screens without an
/// [AppBar]; [SystemChrome] reapplies it because an [AppBar] region at the
/// top of the screen is the one Flutter sends, and that region now carries
/// the same style via [AppBarTheme.systemOverlayStyle].
class _SystemNavigationStyle extends StatefulWidget {
  const _SystemNavigationStyle({required this.child});

  final Widget child;

  @override
  State<_SystemNavigationStyle> createState() => _SystemNavigationStyleState();
}

class _SystemNavigationStyleState extends State<_SystemNavigationStyle>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _apply();
  }

  @override
  void didChangePlatformBrightness() {
    _apply();
  }

  void _apply() {
    SystemChrome.setSystemUIOverlayStyle(
      strivaraSystemUiOverlay(Theme.of(context).brightness),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: strivaraSystemUiOverlay(Theme.of(context).brightness),
      child: widget.child,
    );
  }
}
