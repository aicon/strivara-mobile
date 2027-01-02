import 'dart:async';

import 'package:strivara/core/constants/ui_constants.dart';
import 'package:strivara/core/services/app_scope.dart';
import 'package:strivara/core/utils/dialog_utils.dart';
import 'package:strivara/core/utils/error_localizations.dart';
import 'package:strivara/features/health/controllers/health_sync_controller.dart';
import 'package:strivara/features/health/models/health_authorization_status.dart';
import 'package:strivara/features/health/models/health_data_access_details.dart';
import 'package:strivara/features/health/models/health_sdk_status.dart';
import 'package:strivara/l10n/app_localizations.dart';
import 'package:strivara/shared/adaptive/adaptive.dart';
import 'package:strivara/shared/state/owned_controllers.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// Health Connect / HealthKit access for Strivara.
///
/// Android: one action — open Health Connect focused on this app (requests
/// grants, then the per-app HC permission screen). Revoke only in HC itself.
/// iOS: short instructions to review access in Apple Health.
class HealthAccessScreen extends StatefulWidget {
  const HealthAccessScreen({super.key, this.controller});

  final HealthSyncController? controller;

  @override
  State<HealthAccessScreen> createState() => _HealthAccessScreenState();
}

class _HealthAccessScreenState extends State<HealthAccessScreen>
    with OwnedControllers {
  late final HealthSyncController _controller;

  @override
  void initState() {
    super.initState();
    _controller = registerController(
      widget.controller,
      () => AppScope.servicesOf(
        context,
        listen: false,
      ).createHealthSyncController(),
    );
    _controller.loadStatus(discoverImportable: false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final state = _controller.state;
        return AdaptiveScaffold(
          title: l10n.healthAccessScreenTitle,
          body: state.isCheckingStatus
              ? const Center(child: AdaptiveLoadingIndicator())
              : state.error != null &&
                    state.sdkStatus == HealthSdkStatus.unsupported
              ? _StatusErrorBody(
                  error: state.error!,
                  onRetry: () {
                    unawaited(
                      _controller.loadStatus(discoverImportable: false),
                    );
                  },
                )
              : switch (state.sdkStatus) {
                  HealthSdkStatus.unsupported => Center(
                    child: Padding(
                      padding: const EdgeInsets.all(
                        UIConstants.paddingStandard,
                      ),
                      child: Text(
                        l10n.healthSyncUnsupported,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                  HealthSdkStatus.needsProviderInstall => _InstallProviderBody(
                    onInstall: _controller.installHealthConnect,
                  ),
                  HealthSdkStatus.available => _buildAvailableBody(l10n),
                },
        );
      },
    );
  }

  Widget _buildAvailableBody(AppLocalizations l10n) {
    final isIos = defaultTargetPlatform == TargetPlatform.iOS;
    final state = _controller.state;
    final auth = state.authStatus;
    final details = state.accessDetails;
    final statusText = switch (auth) {
      HealthAuthorizationStatus.granted => l10n.deviceAccessHealthSetUp,
      HealthAuthorizationStatus.denied => l10n.deviceAccessHealthNeedsAttention,
      HealthAuthorizationStatus.notDetermined =>
        l10n.deviceAccessHealthNotConnected,
    };

    return ListView(
      padding: const EdgeInsets.all(UIConstants.paddingStandard),
      children: [
        Text(
          l10n.healthAccessOpenDescription,
          style: Theme.of(context).textTheme.bodyMedium,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: UIConstants.paddingStandard),
        Text(
          statusText,
          style: Theme.of(context).textTheme.bodySmall,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: UIConstants.paddingLarge),
        if (isIos)
          AdaptiveButton(
            label: l10n.healthAccessReviewIos,
            onPressed: () => DialogUtils.showMessage(
              context,
              l10n.healthAccessReviewIosInstructions,
            ),
          )
        else
          _HealthConnectOpenButton(
            label: l10n.healthAccessOpenHealthConnect,
            onPressed: () {
              unawaited(_controller.openHealthConnectForApp());
            },
          ),
        if (state.error case final error?) ...[
          const SizedBox(height: UIConstants.paddingSmall),
          Text(
            localizedErrorMessage(error, l10n),
            style: TextStyle(color: Theme.of(context).colorScheme.error),
            textAlign: TextAlign.center,
          ),
        ],
        const SizedBox(height: UIConstants.paddingLarge),
        if (details.canInspectIndividualPermissions) ...[
          AdaptiveListSection(
            header: l10n.healthAccessReadPermissions,
            children: [
              _PermissionStatusRow(
                label: l10n.healthAccessWorkouts,
                status: details.workouts,
              ),
              _PermissionStatusRow(
                label: l10n.healthAccessWorkoutRoutes,
                status: details.workoutRoutes,
              ),
              _PermissionStatusRow(
                label: l10n.healthAccessHeartRate,
                status: details.heartRate,
              ),
              _PermissionStatusRow(
                label: l10n.healthAccessDistance,
                status: details.distance,
              ),
              _PermissionStatusRow(
                label: l10n.healthAccessCalories,
                status: details.calories,
              ),
              _PermissionStatusRow(
                label: l10n.healthAccessSteps,
                status: details.steps,
              ),
            ],
          ),
          const SizedBox(height: UIConstants.paddingStandard),
          AdaptiveListSection(
            header: l10n.healthAccessWritePermissions,
            children: [
              _PermissionStatusRow(
                label: l10n.healthAccessWriteWorkouts,
                status: details.writeWorkouts,
              ),
              _PermissionStatusRow(
                label: l10n.healthAccessWriteWorkoutRoutes,
                status: details.writeWorkoutRoutes,
              ),
            ],
          ),
          const SizedBox(height: UIConstants.paddingLarge),
        ] else ...[
          Text(
            l10n.healthAccessSystemManagedNotice,
            style: Theme.of(context).textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: UIConstants.paddingLarge),
        ],
        Text(
          l10n.healthAccessDisconnectInProviderHint,
          style: Theme.of(context).textTheme.bodySmall,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

class _PermissionStatusRow extends StatelessWidget {
  const _PermissionStatusRow({
    required this.label,
    required this.status,
  });

  final String label;
  final HealthDataAccessStatus status;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final allowed = status == HealthDataAccessStatus.allowed;
    return AdaptiveListTile(
      leading: Icon(
        allowed ? Icons.check_circle_outline : Icons.error_outline,
        color: allowed ? scheme.primary : scheme.onSurfaceVariant,
      ),
      title: label,
      subtitle: allowed
          ? l10n.healthAccessAllowed
          : l10n.healthAccessNeedsAttention,
    );
  }
}

class _HealthConnectOpenButton extends StatelessWidget {
  const _HealthConnectOpenButton({
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.primaryContainer,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: UIConstants.paddingStandard,
            vertical: UIConstants.paddingStandard,
          ),
          child: Row(
            children: [
              // Health Connect–style heart mark (platform HC icon is not a
              // public asset; this keeps the control recognizable).
              Icon(
                Icons.favorite,
                size: 36,
                color: scheme.primary,
              ),
              const SizedBox(width: UIConstants.paddingStandard),
              Expanded(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: scheme.onPrimaryContainer,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Icon(Icons.open_in_new, color: scheme.onPrimaryContainer),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusErrorBody extends StatelessWidget {
  const _StatusErrorBody({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(UIConstants.paddingStandard),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              localizedErrorMessage(error, l10n),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: UIConstants.paddingStandard),
            AdaptiveButton(
              label: l10n.activityHistoryRefresh,
              onPressed: onRetry,
            ),
          ],
        ),
      ),
    );
  }
}

class _InstallProviderBody extends StatelessWidget {
  const _InstallProviderBody({required this.onInstall});

  final VoidCallback onInstall;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(UIConstants.paddingStandard),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.monitor_heart_outlined, size: 48),
            const SizedBox(height: UIConstants.paddingStandard),
            Text(
              l10n.healthSyncInstallProviderDescription,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: UIConstants.paddingStandard),
            AdaptiveButton(
              label: l10n.healthSyncInstallProvider,
              onPressed: onInstall,
            ),
          ],
        ),
      ),
    );
  }
}
