import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:strivara/core/services/app_scope.dart';
import 'package:strivara/core/services/location_permission_bridge.dart';
import 'package:strivara/core/services/location_service.dart';
import 'package:strivara/core/services/location_settings_builder.dart';
import 'package:strivara/core/constants/map_constants.dart';
import 'package:strivara/core/utils/dialog_utils.dart';
import 'package:strivara/core/utils/platform_utils.dart';
import 'package:strivara/features/activity/controllers/activity_recording_controller.dart';
import 'package:strivara/features/activity/models/activity_recording_state.dart';
import 'package:strivara/features/activity/models/activity_track_point.dart';
import 'package:strivara/features/activity/models/activity_track_segment.dart';
import 'package:strivara/features/activity/models/activity_type.dart';
import 'package:strivara/features/activity/models/audio_announcement_config.dart';
import 'package:strivara/features/activity/models/recorded_sensor_sample.dart';
import 'package:strivara/features/activity/screens/activity_history_screen.dart';
import 'package:strivara/features/activity/services/activity_stats_formatter_scope.dart';
import 'package:strivara/features/activity/services/activity_title_formatter.dart';
import 'package:strivara/features/activity/services/activity_track_outlier_filter.dart';
import 'package:strivara/features/activity/widgets/activity_recording_controls.dart';
import 'package:strivara/features/activity/widgets/activity_stop_confirmation_dialog.dart';
import 'package:strivara/features/map/controllers/map_display_settings_controller.dart';
import 'package:strivara/features/map/repositories/map_settings_repository.dart';
import 'package:strivara/features/map/controllers/map_sensor_controller.dart';
import 'package:strivara/features/map/controllers/map_state_controller.dart';
import 'package:strivara/features/sensors/models/sensor_measurement.dart';
import 'package:strivara/l10n/app_localizations.dart';
import 'package:strivara/shared/adaptive/adaptive.dart';
import 'package:strivara/shared/state/owned_controllers.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({
    super.key,
    this.controller,
    this.activityController,
    this.sensorControllers,
    this.locationService,
    this.mapSettings,
    this.mapDisplaySettings,
  });

  final MapStateController? controller;
  final ActivityRecordingController? activityController;
  final Map<SensorMeasurementKind, MapSensorController>? sensorControllers;
  final LocationService? locationService;
  final MapSettingsRepository? mapSettings;
  final MapDisplaySettingsController? mapDisplaySettings;

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen>
    with OwnedControllers, WidgetsBindingObserver {
  static const double _activityOverlayTrailingReservedWidth =
      LocationMarkerConstants.buttonSize +
      LocationMarkerConstants.buttonOuterPadding * 2;
  static const ActivityTrackOutlierFilter _outlierFilter =
      ActivityTrackOutlierFilter();

  final MapController _mapController = MapController();
  late final MapStateController _controller;
  late final ActivityRecordingController _activityController;
  late final MapDisplaySettingsController _mapDisplaySettings;
  late final Map<SensorMeasurementKind, MapSensorController> _sensorControllers;
  List<ActivityTrackSegment>? _cachedRawSegments;
  int _cachedSegmentCount = -1;
  int _cachedTotalPoints = -1;
  DateTime? _cachedLastTimestamp;
  ActivityType? _cachedFilteredActivityType;
  List<ActivityTrackSegment> _cachedFilteredSegments = const [];
  List<Polyline> _cachedRoutePolylines = const [];
  LatLng? _lastFollowedLocation;
  bool _centeredInitialLocation = false;
  bool _isStopConfirmationOpen = false;
  bool _isBackgroundPermissionFlowOpen = false;
  StreamSubscription<bool>? _locationPermissionSub;

  @override
  void initState() {
    super.initState();
    final services = AppScope.servicesOf(context, listen: false);
    _mapDisplaySettings = observeController(
      widget.mapDisplaySettings ?? services.mapDisplaySettingsController,
      onChanged: _handleControllerChanged,
    );
    unawaited(_mapDisplaySettings.load());
    _controller = registerController(
      widget.controller,
      _createController,
      onChanged: _handleControllerChanged,
    );
    _activityController = observeController(
      widget.activityController ?? services.activityRecordingController,
      onChanged: _handleControllerChanged,
    );
    final injectedSensorControllers = widget.sensorControllers;
    final sensorServices = services.sensorServices;
    _sensorControllers = {
      for (final entry in sensorServices.entries)
        entry.key: registerController(
          injectedSensorControllers?[entry.key],
          () => MapSensorController(service: entry.value, kind: entry.key),
        ),
    };
    // Reconnect any remembered sensors on map open so the user does not have to
    // visit the Sensors screen first; drives the top-of-map indicators (one
    // pill per connected/searching sensor).
    for (final controller in _sensorControllers.values) {
      controller.initialize();
    }
    _locationPermissionSub = LocationPermissionBridge.results.listen((granted) {
      if (!mounted) {
        return;
      }
      unawaited(_controller.onLocationPermissionResult(granted));
    });
    unawaited(LocationPermissionBridge.deliverPending());
    WidgetsBinding.instance.addObserver(this);
    _controller.initialize();
    // Recovery runs at app root ([App] lifecycle), not on map open.
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_controller.onAppResumed());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_locationPermissionSub?.cancel());
    // OwnedControllers.dispose() (via super) tears down the registered
    // controllers; the MapController is owned directly here, so dispose it too.
    _mapController.dispose();
    super.dispose();
  }

  MapStateController _createController() {
    final services = AppScope.servicesOf(context, listen: false);
    return MapStateController(
      locationService: widget.locationService ?? services.location,
      mapSettingsRepository:
          widget.mapSettings ?? services.createMapSettingsRepository(),
    );
  }

  void _handleControllerChanged() {
    if (!mounted) {
      return;
    }

    unawaited(
      _controller.setRecordingActive(_activityController.state.isActive),
    );
    setState(() {});
    _syncMapToLocationState();
  }

  void _syncMapToLocationState() {
    if (!_shouldShowLocationMarker) {
      return;
    }

    final displayLocation = _displayLocation;

    if (!_centeredInitialLocation) {
      _centeredInitialLocation = true;
      _lastFollowedLocation = displayLocation;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _mapController.move(displayLocation, MapConstants.initialLoadZoom);
      });
      return;
    }

    if (!_controller.isLocationLocked ||
        _lastFollowedLocation == displayLocation) {
      return;
    }

    _lastFollowedLocation = displayLocation;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _mapController.move(displayLocation, _mapController.camera.zoom);
    });
  }

  /// Toggle location lock
  void _toggleLocationLock() {
    _controller.toggleLocationLock();

    // If locking, center on current position
    if (_controller.isLocationLocked && _shouldShowLocationMarker) {
      _mapController.moveAndRotate(
        _displayLocation,
        _mapController.camera.zoom,
        0,
      );
    }
  }

  /// Handle map movement by user - unlock location
  void _onMapMoved() {
    _controller.unlockLocation();
  }

  Future<void> _confirmStopActivity() async {
    final state = _activityController.state;
    if (_isStopConfirmationOpen || (!state.isActive && !state.canRecover)) {
      return;
    }

    _isStopConfirmationOpen = true;
    final action = await showActivityStopConfirmationDialog(context);
    _isStopConfirmationOpen = false;

    if (!mounted) {
      return;
    }

    switch (action) {
      case ActivityStopAction.cancel:
        return;
      case ActivityStopAction.stop:
        await _activityController.stop();
      case ActivityStopAction.discard:
        await _activityController.discard();
    }
  }

  Future<void> _startActivity(ActivityType type) async {
    if (_isBackgroundPermissionFlowOpen) {
      return;
    }

    final l10n = AppLocalizations.of(context)!;
    final backgroundTrackingReady = await _activityController
        .isBackgroundTrackingReady();
    if (!mounted) {
      return;
    }

    if (!backgroundTrackingReady) {
      _isBackgroundPermissionFlowOpen = true;
      final shouldContinue = await DialogUtils.showConfirmDialog(
        context,
        title: l10n.activityBackgroundPermissionTitle,
        message: l10n.activityBackgroundPermissionMessage,
        confirmText: l10n.activityBackgroundPermissionContinue,
      );
      _isBackgroundPermissionFlowOpen = false;
      if (!mounted || !shouldContinue) {
        return;
      }

      final permissionReady = await _activityController
          .requestBackgroundTrackingPermission();
      if (!mounted) {
        return;
      }
      if (!permissionReady) {
        _isBackgroundPermissionFlowOpen = true;
        final openSettings = await DialogUtils.showConfirmDialog(
          context,
          title: l10n.activityBackgroundPermissionSettingsTitle,
          message: l10n.activityBackgroundPermissionSettingsMessage,
          confirmText: l10n.activityOpenSettings,
        );
        _isBackgroundPermissionFlowOpen = false;
        if (mounted && openSettings) {
          await _activityController.openLocationSettings();
        }
        return;
      }
    }

    _activityController.configureAudioAnnouncements(
      AudioAnnouncementConfig.build(
        l10n: l10n,
        settings: AppScope.servicesOf(
          context,
          listen: false,
        ).audioAnnouncementSettingsController.settings,
        activityType: type,
        measurementSystem: context.measurementSystem,
        languageTag: context.numberFormatLocale,
      ),
    );
    await _activityController.openActiveOrStart(type);
  }

  Future<void> _deleteCompletedActivity() async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await DialogUtils.showConfirmDialog(
      context,
      title: l10n.activityDeleteLocalConfirmTitle,
      message: l10n.activityDeleteLocalConfirmMessage,
      confirmText: l10n.activityDeleteLocal,
      isDestructive: true,
    );
    if (!mounted || !confirmed) {
      return;
    }
    await _activityController.discard();
  }

  void _openActivityHistory() {
    adaptivePush<void>(context, (context) => const ActivityHistoryScreen());
  }

  /// Build map options with common configuration
  MapOptions _buildMapOptions() {
    return MapOptions(
      initialCenter: _controller.currentLocation,
      initialZoom: MapConstants.defaultZoom,
      minZoom: MapConstants.minZoom,
      maxZoom: MapConstants.maxZoom,
      onPositionChanged: (position, hasGesture) {
        // Only unlock if user manually moved the map
        if (hasGesture) {
          _onMapMoved();
        }
      },
    );
  }

  List<ActivityTrackSegment> _filteredLiveSegments() {
    final state = _activityController.state;
    final raw = state.segments;
    final type = state.activityType;
    final segmentCount = raw.length;
    final totalPoints = state.points.length;
    final lastTimestamp = totalPoints > 0 ? state.points.last.timestamp : null;
    if (identical(raw, _cachedRawSegments) &&
        segmentCount == _cachedSegmentCount &&
        totalPoints == _cachedTotalPoints &&
        lastTimestamp == _cachedLastTimestamp &&
        type == _cachedFilteredActivityType) {
      return _cachedFilteredSegments;
    }
    _cachedRawSegments = raw;
    _cachedSegmentCount = segmentCount;
    _cachedTotalPoints = totalPoints;
    _cachedLastTimestamp = lastTimestamp;
    _cachedFilteredActivityType = type;
    _cachedFilteredSegments = _outlierFilter.filter(raw, type);
    _cachedRoutePolylines = _cachedFilteredSegments
        .where((segment) => segment.points.length > 1)
        .map(
          (segment) => Polyline(
            points: [
              for (final point in segment.points)
                LatLng(point.latitude, point.longitude),
            ],
            strokeWidth: ActivityRouteConstants.strokeWidth,
            color: LocationMarkerConstants.activityBlue,
          ),
        )
        .toList(growable: false);
    return _cachedFilteredSegments;
  }

  ActivityTrackPoint? _lastTrackPoint(List<ActivityTrackSegment> segments) {
    for (var i = segments.length - 1; i >= 0; i -= 1) {
      if (segments[i].points.isNotEmpty) {
        return segments[i].points.last;
      }
    }
    return null;
  }

  /// Build map layers (tile + marker)
  List<Widget> _buildMapLayers(
    BuildContext context,
    List<ActivityTrackSegment> filteredSegments,
  ) {
    final lastFiltered = _lastTrackPoint(filteredSegments);
    final routePolylines = _cachedRoutePolylines;

    return [
      TileLayer(
        urlTemplate: _controller.tileServerUrl,
        userAgentPackageName: MapConstants.userAgent,
      ),
      if (routePolylines.isNotEmpty) PolylineLayer(polylines: routePolylines),
      if (_shouldShowLocationMarker)
        MarkerLayer(
          markers: [
            Marker(
              point: _displayLocationFor(lastFiltered),
              width: LocationMarkerConstants.markerSize,
              height: LocationMarkerConstants.markerSize,
              alignment: Alignment.center,
              child: _LocationMarker(heading: _displayHeadingFor(lastFiltered)),
            ),
          ],
        ),
    ];
  }

  bool get _shouldShowLocationMarker {
    return _controller.hasLocationPermission ||
        _activityController.state.points.isNotEmpty;
  }

  LatLng _displayLocationFor(ActivityTrackPoint? lastFiltered) {
    if (lastFiltered != null) {
      return LatLng(lastFiltered.latitude, lastFiltered.longitude);
    }
    final points = _activityController.state.points;
    if (points.isEmpty) {
      return _controller.currentLocation;
    }
    final lastPoint = points.last;
    return LatLng(lastPoint.latitude, lastPoint.longitude);
  }

  double _displayHeadingFor(ActivityTrackPoint? lastFiltered) {
    if (lastFiltered != null) {
      return lastFiltered.headingDegrees ?? _controller.heading;
    }
    final points = _activityController.state.points;
    if (points.isEmpty) {
      return _controller.heading;
    }
    return points.last.headingDegrees ?? _controller.heading;
  }

  LatLng get _displayLocation =>
      _displayLocationFor(_lastTrackPoint(_filteredLiveSegments()));

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    _activityController.configureBackgroundTracking(
      BackgroundLocationConfig(
        notificationTitle: l10n.activityTrackingNotificationTitle,
        notificationText: l10n.activityTrackingNotificationText,
      ),
    );
    _activityController.configureActivityTitleBuilder(
      (type, startedAt) => const ActivityTitleFormatter().format(
        l10n: l10n,
        type: type,
        startedAt: startedAt,
      ),
    );
    final filteredSegments = _filteredLiveSegments();

    return AdaptiveScaffold(
      safeArea: false,
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: _buildMapOptions(),
            children: _buildMapLayers(context, filteredSegments),
          ),
          if (_controller.isLoadingLocation)
            const Center(child: AdaptiveLoadingIndicator()),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(
                  LocationMarkerConstants.buttonOuterPadding,
                ),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ListenableBuilder(
                    listenable: Listenable.merge([
                      _controller,
                      _activityController,
                      ..._sensorControllers.values,
                    ]),
                    builder: (context, _) {
                      final recording = _activityController.state;
                      if (recording.isActive) {
                        return _RecordingMapSensorIndicators(
                          recording: recording,
                          controllers: _sensorControllers.values.toList(),
                          showHeartRate:
                              _mapDisplaySettings.showHeartRateDuringRecording,
                        );
                      }
                      return _MapSensorIndicators(
                        controllers: _sensorControllers.values.toList(),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
          ActivityRecordingControls(
            state: _activityController.state,
            selectedActivityType: _activityController.selectedActivityType,
            trailingReservedWidth: _activityOverlayTrailingReservedWidth,
            onActivityTypeChanged: _activityController.selectActivityType,
            onStart: _startActivity,
            onPause: _activityController.pause,
            onResume: _activityController.resume,
            onStop: _confirmStopActivity,
            uploadStatus: _activityController.uploadStatus,
            uploadError: _activityController.uploadError,
            onRetryUpload: _activityController.uploadCompletedGpx,
            onDone: _activityController.clearCompleted,
            onDelete: _deleteCompletedActivity,
            onViewHistory: _openActivityHistory,
            onOpenLocationSettings: _activityController.openLocationSettings,
            hideUploadProgress: _activityController.quietUploadUi,
          ),
        ],
      ),
      floatingActionButton: AdaptiveFloatingActionButton(
        onPressed: _toggleLocationLock,
        tooltip: l10n.myLocation,
        materialIcon: _controller.isLocationLocked
            ? Icons.my_location
            : Icons.location_searching,
        cupertinoIcon: _controller.isLocationLocked
            ? CupertinoIcons.location_solid
            : CupertinoIcons.location,
      ),
    );
  }
}

/// Shared rounded pill container for the top-of-map indicators.
class _MapPill extends StatelessWidget {
  const _MapPill({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isApplePlatform = PlatformUtils.isApplePlatform;
    final backgroundColor = isApplePlatform
        ? CupertinoDynamicColor.resolve(
            CupertinoTheme.of(context).barBackgroundColor,
            context,
          )
        : Theme.of(context).colorScheme.surface;
    final textColor = isApplePlatform
        ? CupertinoColors.label.resolveFrom(context)
        : Theme.of(context).colorScheme.onSurface;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
            blurRadius: 8,
            color: Color(0x33000000),
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: DefaultTextStyle.merge(
          style: TextStyle(color: textColor, fontWeight: FontWeight.w600),
          child: child,
        ),
      ),
    );
  }
}

/// The top-of-map row of live sensor indicators.
///
/// One pill per heart-rate / power / cadence sensor that is connected or
/// searching. GPS state is the map marker and the center loader, as in Endurain.
class _MapSensorIndicators extends StatelessWidget {
  const _MapSensorIndicators({required this.controllers});

  final List<MapSensorController> controllers;

  @override
  Widget build(BuildContext context) {
    final chips = <Widget>[];
    for (final controller in controllers) {
      switch (controller.status) {
        case MapSensorStatus.connected:
          chips.add(
            _MapSensorChip(
              kind: controller.kind,
              value: controller.currentValue!,
            ),
          );
        case MapSensorStatus.searching:
          chips.add(_MapSensorSearchingChip(kind: controller.kind));
        case MapSensorStatus.idle:
          break;
      }
    }
    if (chips.isEmpty) {
      return const SizedBox.shrink();
    }
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: WrapAlignment.center,
      children: chips,
    );
  }
}

/// Map sensor pills while an activity is recording/paused.
///
/// Reads live values from [ActivityRecordingState] (fed by native
/// `sensorReading` events on Android) instead of the Dart BLE
/// [MapSensorController], which is disconnected during native handoff.
class _RecordingMapSensorIndicators extends StatelessWidget {
  const _RecordingMapSensorIndicators({
    required this.recording,
    required this.controllers,
    required this.showHeartRate,
  });

  final ActivityRecordingState recording;
  final List<MapSensorController> controllers;
  final bool showHeartRate;

  static RecordedSensorKind _recordedKind(SensorMeasurementKind kind) {
    return switch (kind) {
      SensorMeasurementKind.heartRate => RecordedSensorKind.heartRate,
      SensorMeasurementKind.power => RecordedSensorKind.power,
      SensorMeasurementKind.cadence => RecordedSensorKind.cadence,
    };
  }

  @override
  Widget build(BuildContext context) {
    final chips = <Widget>[];
    for (final controller in controllers) {
      if (controller.kind == SensorMeasurementKind.heartRate &&
          !showHeartRate) {
        continue;
      }
      final recordedKind = _recordedKind(controller.kind);
      final value = recording.currentSensorValue(recordedKind);
      if (value != null) {
        chips.add(_MapSensorChip(kind: controller.kind, value: value));
      } else if (controller.status != MapSensorStatus.idle) {
        // Remembered sensor handed off to native; awaiting first reading.
        chips.add(_MapSensorSearchingChip(kind: controller.kind));
      }
    }
    if (chips.isEmpty) {
      return const SizedBox.shrink();
    }
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: WrapAlignment.center,
      children: chips,
    );
  }
}

/// The icon for a map sensor pill of [kind], matching the Sensors screen glyphs.
AdaptiveIcon _mapSensorIcon(SensorMeasurementKind kind) {
  return switch (kind) {
    SensorMeasurementKind.heartRate => const AdaptiveIcon(
      materialIcon: Icons.favorite,
      cupertinoIcon: CupertinoIcons.heart_fill,
      color: Color(0xFFE53935),
      size: 16,
    ),
    SensorMeasurementKind.power => const AdaptiveIcon(
      materialIcon: Icons.bolt,
      cupertinoIcon: CupertinoIcons.bolt_fill,
      size: 16,
    ),
    SensorMeasurementKind.cadence => const AdaptiveIcon(
      materialIcon: Icons.autorenew,
      cupertinoIcon: CupertinoIcons.arrow_2_circlepath,
      size: 16,
    ),
  };
}

/// The localized live value for a map sensor pill of [kind].
String _mapSensorValueLabel(
  AppLocalizations l10n,
  SensorMeasurementKind kind,
  int value,
) {
  return switch (kind) {
    SensorMeasurementKind.heartRate => l10n.sensorsBpm('$value'),
    SensorMeasurementKind.power => l10n.sensorsWatts('$value'),
    SensorMeasurementKind.cadence => l10n.sensorsRpm('$value'),
  };
}

/// Compact pill showing a live sensor value on the map.
class _MapSensorChip extends StatelessWidget {
  const _MapSensorChip({required this.kind, required this.value});

  final SensorMeasurementKind kind;
  final int value;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return _MapPill(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _mapSensorIcon(kind),
          const SizedBox(width: 6),
          Text(_mapSensorValueLabel(l10n, kind, value)),
        ],
      ),
    );
  }
}

/// Compact pill shown while a remembered sensor of [kind] is being
/// (re)connected.
class _MapSensorSearchingChip extends StatelessWidget {
  const _MapSensorSearchingChip({required this.kind});

  final SensorMeasurementKind kind;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return _MapPill(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _mapSensorIcon(kind),
          const SizedBox(width: 6),
          const SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator.adaptive(strokeWidth: 2),
          ),
          const SizedBox(width: 8),
          Text(l10n.sensorsScanning),
        ],
      ),
    );
  }
}

/// Blue dot with white border and directional cone
class _LocationMarker extends StatelessWidget {
  const _LocationMarker({required this.heading});

  final double heading;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: heading * math.pi / 180, // Convert degrees to radians
      child: CustomPaint(
        size: const Size(
          LocationMarkerConstants.markerSize,
          LocationMarkerConstants.markerSize,
        ),
        painter: _LocationMarkerPainter(),
      ),
    );
  }
}

/// Custom painter for the location marker
class _LocationMarkerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 5;

    // Draw directional cone (pointing upward when heading is 0)
    final conePaint = Paint()
      ..color = LocationMarkerConstants.activityBlue.withValues(
        alpha: LocationMarkerConstants.coneOpacity,
      )
      ..style = PaintingStyle.fill;

    final conePath = ui.Path()
      ..moveTo(center.dx, center.dy) // Center of circle
      ..lineTo(
        center.dx - radius * LocationMarkerConstants.coneWidthMultiplier,
        center.dy - radius * LocationMarkerConstants.coneHeightMultiplier,
      ) // Left point
      ..arcToPoint(
        Offset(
          center.dx + radius * LocationMarkerConstants.coneWidthMultiplier,
          center.dy - radius * LocationMarkerConstants.coneHeightMultiplier,
        ), // Right point
        radius: Radius.circular(
          radius * LocationMarkerConstants.coneArcRadiusMultiplier,
        ),
        clockwise: true,
      )
      ..close();

    canvas.drawPath(conePath, conePaint);

    // Draw white border circle
    final borderPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;

    canvas.drawCircle(
      center,
      radius + LocationMarkerConstants.borderWidth,
      borderPaint,
    );

    // Draw blue dot
    final dotPaint = Paint()
      ..color = LocationMarkerConstants.activityBlue
      ..style = PaintingStyle.fill;

    canvas.drawCircle(center, radius, dotPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
