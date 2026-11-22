import 'package:strivara/core/constants/ui_constants.dart';
import 'package:strivara/core/services/app_scope.dart';
import 'package:strivara/features/settings/controllers/connection_cue_settings_controller.dart';
import 'package:strivara/l10n/app_localizations.dart';
import 'package:strivara/shared/adaptive/adaptive.dart';
import 'package:material_ui/material_ui.dart';

/// Spoken GPS and heart-rate strap connection changes.
///
/// Each edge has its own switch. Cues are spoken only during a live recording
/// (including auto-pause), by the existing announcement engine.
class ConnectionCueSettingsScreen extends StatelessWidget {
  const ConnectionCueSettingsScreen({super.key, this.controller});

  final ConnectionCueSettingsController? controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final settingsController =
        controller ??
        AppScope.servicesOf(
          context,
          listen: false,
        ).connectionCueSettingsController;

    return AdaptiveScaffold(
      title: l10n.connectionCuesTitle,
      body: ListenableBuilder(
        listenable: settingsController,
        builder: (context, _) {
          final settings = settingsController.settings;
          return ListView(
            padding: const EdgeInsets.all(UIConstants.paddingStandard),
            children: [
              Padding(
                padding: const EdgeInsets.only(
                  left: UIConstants.paddingStandard,
                  right: UIConstants.paddingStandard,
                  bottom: UIConstants.paddingCompact,
                ),
                child: Text(
                  l10n.connectionCuesOnlyWhileRecording,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              AdaptiveListSection(
                children: [
                  AdaptiveSwitchListTile(
                    title: l10n.connectionCuesGpsLost,
                    value: settings.gpsLost,
                    onChanged: settingsController.setGpsLost,
                  ),
                  AdaptiveSwitchListTile(
                    title: l10n.connectionCuesGpsFound,
                    value: settings.gpsFound,
                    onChanged: settingsController.setGpsFound,
                  ),
                  AdaptiveSwitchListTile(
                    title: l10n.connectionCuesBleLost,
                    value: settings.heartRateLost,
                    onChanged: settingsController.setHeartRateLost,
                  ),
                  AdaptiveSwitchListTile(
                    title: l10n.connectionCuesBleFound,
                    value: settings.heartRateFound,
                    onChanged: settingsController.setHeartRateFound,
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}
