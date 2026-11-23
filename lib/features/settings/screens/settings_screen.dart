import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:strivara/l10n/app_localizations.dart';
import 'package:strivara/core/services/app_scope.dart';
import 'package:strivara/core/services/platform/url_launcher_service.dart';
import 'package:strivara/core/utils/dialog_utils.dart';
import 'package:strivara/features/activity/screens/activity_history_screen.dart';
import 'package:strivara/features/activity/screens/auto_pause_settings_screen.dart';
import 'package:strivara/features/health/controllers/health_sync_controller.dart';
import 'package:strivara/features/health/models/health_authorization_status.dart';
import 'package:strivara/features/health/screens/health_sync_screen.dart';
import 'package:strivara/features/settings/controllers/locale_controller.dart';
import 'package:strivara/features/settings/controllers/settings_controller.dart';
import 'package:strivara/features/settings/screens/activity_type_settings_screen.dart';
import 'package:strivara/features/settings/screens/audio_announcement_settings_screen.dart';
import 'package:strivara/features/settings/screens/connection_cue_settings_screen.dart';
import 'package:strivara/features/settings/screens/device_access_screen.dart';
import 'package:strivara/features/settings/screens/diagnostics_screen.dart';
import 'package:strivara/features/settings/screens/language_settings_screen.dart';
import 'package:strivara/features/settings/screens/server_settings_screen.dart';
import 'package:strivara/features/settings/screens/units_settings_screen.dart';
import 'package:strivara/features/sensors/screens/sensor_settings_screen.dart';
import 'package:strivara/core/constants/ui_constants.dart';
import 'package:strivara/shared/adaptive/adaptive.dart';
import 'package:strivara/shared/state/owned_controllers.dart';

/// Public GitHub repository for this fork, opened from the settings screen.
const String _sourceCodeUrl = 'https://github.com/aicon/strivara-mobile';

/// Ko-fi support page linked from the settings footer.
const String _buyMeACoffeeUrl = 'https://ko-fi.com/aiconwg';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    this.onLogout,
    this.isGuest = false,
    this.onSignIn,
    this.controller,
    this.localeController,
    this.urlLauncherService,
  });

  final VoidCallback? onLogout;

  /// Whether the app is running in local-only guest mode (no server session).
  /// Guests see a "sign in / connect a server" entry instead of server
  /// settings.
  final bool isGuest;

  /// Invoked when a guest chooses to connect a server / sign in.
  final VoidCallback? onSignIn;

  /// Optional route-owned controller override (tests).
  final SettingsController? controller;

  final LocaleController? localeController;
  final UrlLauncherService? urlLauncherService;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with OwnedControllers, WidgetsBindingObserver {
  late final SettingsController _controller;
  late final bool _healthSyncEnabled;
  late final UrlLauncherService _urlLauncherService;
  HealthSyncController? _healthMenuController;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final services = AppScope.servicesOf(context, listen: false);
    _healthSyncEnabled = services.config.healthSyncEnabled;
    _urlLauncherService = widget.urlLauncherService ?? services.urlLauncher;
    _controller = registerController(
      widget.controller,
      services.createSettingsController,
      onChanged: _onControllerChanged,
    );
    unawaited(_controller.load());
    if (_healthSyncEnabled && !widget.isGuest) {
      _healthMenuController = services.createHealthSyncController()
        ..addListener(_onControllerChanged);
      unawaited(
        _healthMenuController!.loadStatus(discoverImportable: false),
      );
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    final health = _healthMenuController;
    if (health != null) {
      health.removeListener(_onControllerChanged);
      health.dispose();
      _healthMenuController = null;
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(
        _healthMenuController?.loadStatus(discoverImportable: false),
      );
    }
  }

  void _onControllerChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  /// Health Sync import UI only after HC/HealthKit grants exist.
  bool get _showHealthSyncMenu {
    if (!_healthSyncEnabled || widget.isGuest) return false;
    final health = _healthMenuController;
    if (health == null || health.state.isCheckingStatus) return false;
    return health.state.authStatus == HealthAuthorizationStatus.granted;
  }

  Future<void> _openSourceCode() async {
    final l10n = AppLocalizations.of(context)!;
    final launched = await _urlLauncherService.launchExternalApplication(
      Uri.parse(_sourceCodeUrl),
    );
    if (!launched && mounted) {
      await DialogUtils.showErrorDialog(context, l10n.openLinkFailed);
    }
  }

  Future<void> _openBuyMeACoffee() async {
    final l10n = AppLocalizations.of(context)!;
    final launched = await _urlLauncherService.launchExternalApplication(
      Uri.parse(_buyMeACoffeeUrl),
    );
    if (!launched && mounted) {
      await DialogUtils.showErrorDialog(context, l10n.openLinkFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final localeController =
        widget.localeController ??
        AppScope.servicesOf(context, listen: false).localeController;
    final currentLocale = localeController.locale;
    final languageSubtitle = currentLocale == null
        ? l10n.languageSystemDefault
        : languageDisplayName(currentLocale);
    final serverUrl = _controller.serverUrl;
    final appVersion = _controller.appVersion;
    final gitHash = _controller.gitCommitHash.trim();
    final versionSuffix = gitHash.isNotEmpty
        ? ' ($gitHash)'
        : (_controller.buildNumber?.isNotEmpty == true
            ? ' (${_controller.buildNumber})'
            : '');
    final versionText = appVersion == null
        ? ''
        : 'Strivara • $appVersion$versionSuffix';
    final footerTextStyle = Theme.of(context).textTheme.bodySmall
        ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);

    // No AppBar title: the active bottom-nav tab already labels this screen,
    // and dropping the header frees a full toolbar of vertical space.
    return AdaptiveScaffold(
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          UIConstants.paddingStandard,
          UIConstants.paddingCompact,
          UIConstants.paddingStandard,
          UIConstants.paddingCompact,
        ),
        children: [
          AdaptiveListSection(
            children: [
              if (widget.isGuest)
                AdaptiveListTile(
                  leading: const AdaptiveIcon(
                    materialIcon: Icons.login,
                    cupertinoIcon: CupertinoIcons.square_arrow_right,
                  ),
                  title: l10n.signInConnectServer,
                  subtitle: l10n.signInConnectServerSubtitle,
                  onTap: widget.onSignIn,
                )
              else
                AdaptiveListTile(
                  leading: const AdaptiveIcon(
                    materialIcon: Icons.dns,
                    cupertinoIcon: CupertinoIcons.globe,
                  ),
                  title: l10n.serverSettings,
                  subtitle: serverUrl == null || serverUrl.isEmpty
                      ? null
                      : l10n.connectedToServer(serverUrl),
                  onTap: () {
                    adaptivePush<void>(
                      context,
                      (context) =>
                          ServerSettingsScreen(onLogout: widget.onLogout),
                    );
                  },
                ),
              AdaptiveListTile(
                leading: const AdaptiveIcon(
                  materialIcon: Icons.language,
                  cupertinoIcon: CupertinoIcons.textformat,
                ),
                title: l10n.language,
                subtitle: languageSubtitle,
                onTap: () {
                  adaptivePush<void>(
                    context,
                    (context) => const LanguageSettingsScreen(),
                  );
                },
              ),
              AdaptiveListTile(
                leading: const AdaptiveIcon(
                  materialIcon: Icons.straighten,
                  cupertinoIcon: CupertinoIcons.arrow_left_right,
                ),
                title: l10n.unitsTitle,
                subtitle: l10n.unitsSubtitle,
                onTap: () {
                  adaptivePush<void>(
                    context,
                    (context) => const UnitsSettingsScreen(),
                  );
                },
              ),
              AdaptiveListTile(
                leading: const AdaptiveIcon(
                  materialIcon: Icons.history,
                  cupertinoIcon: CupertinoIcons.time,
                ),
                title: l10n.activityHistoryTitle,
                subtitle: l10n.activityHistorySettingsSubtitle,
                onTap: () {
                  adaptivePush<void>(
                    context,
                    (context) => const ActivityHistoryScreen(),
                  );
                },
              ),
              AdaptiveListTile(
                leading: const AdaptiveIcon(
                  materialIcon: Icons.sports,
                  cupertinoIcon: CupertinoIcons.sportscourt,
                ),
                title: l10n.settingsActivityTypes,
                subtitle: l10n.settingsActivityTypesHelp,
                onTap: () {
                  adaptivePush<void>(
                    context,
                    (context) => const ActivityTypeSettingsScreen(),
                  );
                },
              ),
              AdaptiveSwitchListTile(
                leading: const AdaptiveIcon(
                  materialIcon: Icons.description,
                  cupertinoIcon: CupertinoIcons.doc_text,
                ),
                title: l10n.activityRetainUploadedGpx,
                subtitle: l10n.activityRetainUploadedGpxSubtitle,
                value: _controller.retainUploadedGpx,
                onChanged: _controller.setRetainUploadedGpx,
              ),
              AdaptiveSwitchListTile(
                leading: const AdaptiveIcon(
                  materialIcon: Icons.favorite,
                  cupertinoIcon: CupertinoIcons.heart_fill,
                ),
                title: l10n.mapShowHeartRateDuringRecording,
                subtitle: l10n.mapShowHeartRateDuringRecordingSubtitle,
                value: _controller.showHeartRateDuringRecording,
                onChanged: _controller.setShowHeartRateDuringRecording,
              ),
              AdaptiveListTile(
                leading: const AdaptiveIcon(
                  materialIcon: Icons.pause_circle_outline,
                  cupertinoIcon: CupertinoIcons.pause_circle,
                ),
                title: l10n.activityAutoPauseTitle,
                subtitle: l10n.activityAutoPauseSubtitle,
                onTap: () {
                  adaptivePush<void>(
                    context,
                    (context) => const AutoPauseSettingsScreen(),
                  );
                },
              ),
              AdaptiveListTile(
                leading: const AdaptiveIcon(
                  materialIcon: Icons.record_voice_over,
                  cupertinoIcon: CupertinoIcons.speaker_2,
                ),
                title: l10n.audioAnnouncementsTitle,
                subtitle: l10n.audioAnnouncementsSubtitle,
                onTap: () {
                  adaptivePush<void>(
                    context,
                    (context) => const AudioAnnouncementSettingsScreen(),
                  );
                },
              ),
              AdaptiveListTile(
                leading: const AdaptiveIcon(
                  materialIcon: Icons.podcasts,
                  cupertinoIcon: CupertinoIcons.dot_radiowaves_left_right,
                ),
                title: l10n.connectionCuesTitle,
                subtitle: l10n.connectionCuesSubtitle,
                onTap: () {
                  adaptivePush<void>(
                    context,
                    (context) => const ConnectionCueSettingsScreen(),
                  );
                },
              ),
              AdaptiveListTile(
                leading: const AdaptiveIcon(
                  materialIcon: Icons.admin_panel_settings_outlined,
                  cupertinoIcon: CupertinoIcons.shield,
                ),
                title: l10n.deviceAccessTitle,
                subtitle: l10n.deviceAccessSubtitle,
                onTap: () {
                  adaptivePush<void>(
                    context,
                    (context) => DeviceAccessScreen(
                      healthSyncEnabled: _healthSyncEnabled,
                    ),
                  );
                },
              ),
              if (_showHealthSyncMenu)
                AdaptiveListTile(
                  leading: const AdaptiveIcon(
                    materialIcon: Icons.monitor_heart,
                    cupertinoIcon: CupertinoIcons.heart,
                  ),
                  title: l10n.healthSyncSettingsTitle,
                  subtitle: l10n.healthSyncSettingsSubtitle,
                  onTap: () {
                    adaptivePush<void>(
                      context,
                      (context) => const HealthSyncScreen(),
                    );
                  },
                ),
              AdaptiveListTile(
                leading: const AdaptiveIcon(
                  materialIcon: Icons.sensors,
                  cupertinoIcon: CupertinoIcons.dot_radiowaves_left_right,
                ),
                title: l10n.sensorsTitle,
                subtitle: l10n.sensorsSettingsSubtitle,
                onTap: () {
                  adaptivePush<void>(
                    context,
                    (context) => const SensorSettingsScreen(),
                  );
                },
              ),
              AdaptiveListTile(
                leading: const AdaptiveIcon(
                  materialIcon: Icons.bug_report,
                  cupertinoIcon: CupertinoIcons.waveform_path_ecg,
                ),
                title: l10n.diagnostics,
                subtitle: l10n.diagnosticsSubtitle,
                onTap: () {
                  adaptivePush<void>(
                    context,
                    (context) => const DiagnosticsScreen(),
                  );
                },
              ),
              AdaptiveListTile(
                leading: const AdaptiveIcon(
                  materialIcon: Icons.code,
                  cupertinoIcon:
                      CupertinoIcons.chevron_left_slash_chevron_right,
                ),
                title: l10n.sourceCode,
                subtitle: l10n.sourceCodeSubtitle,
                onTap: _openSourceCode,
              ),
              AdaptiveListTile(
                leading: const _BuyMeACoffeeIcon(),
                title: l10n.buyMeACoffee,
                subtitle: 'ko-fi.com/aiconwg',
                onTap: _openBuyMeACoffee,
              ),
            ],
          ),
          if (versionText.isNotEmpty) ...[
            const SizedBox(height: UIConstants.paddingCompact),
            Text(
              versionText,
              textAlign: TextAlign.center,
              style: footerTextStyle?.copyWith(fontSize: 11, height: 1.1),
            ),
          ],
        ],
      ),
    );
  }
}

/// Compact Ko-fi-style cup mark: yellow tile + dark cafe icon.
class _BuyMeACoffeeIcon extends StatelessWidget {
  const _BuyMeACoffeeIcon();

  static const Color _yellow = Color(0xFFFFDD00);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 28,
      height: 28,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: _yellow,
        borderRadius: BorderRadius.circular(8),
      ),
      child: const Icon(Icons.local_cafe, size: 18, color: Color(0xFF1A1A1A)),
    );
  }
}

