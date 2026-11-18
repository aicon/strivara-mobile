import 'dart:async';

import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:strivara/core/constants/map_constants.dart';
import 'package:strivara/core/services/location_service.dart';
import 'package:strivara/features/map/repositories/map_settings_repository.dart';
import 'package:strivara/shared/state/safe_notifier.dart';

/// Coarse GPS indicator for the map HUD.
enum MapGpsStatus {
  /// No permission / services off / hard failure.
  unavailable,

  /// Permission OK (or loading) but no recent fix yet.
  acquiring,

  /// Recent position fix (map stream or last known).
  active,
}

class MapStateController extends SafeNotifier {
  MapStateController({
    required this._locationService,
    required MapSettingsRepository mapSettingsRepository,
    DateTime Function()? now,
  }) : _mapSettingsRepository = mapSettingsRepository,
       _now = now ?? DateTime.now;

  static const Duration _freshFixWindow = Duration(seconds: 15);

  final LocationService _locationService;
  final MapSettingsRepository _mapSettingsRepository;
  final DateTime Function() _now;

  StreamSubscription<Position>? _positionSubscription;
  bool _initialized = false;
  bool _recordingActive = false;
  Future<void>? _refreshInFlight;

  LatLng _currentLocation = const LatLng(
    MapConstants.defaultLatitude,
    MapConstants.defaultLongitude,
  );
  String _tileServerUrl = MapConstants.defaultTileServerUrl;
  bool _isLoadingLocation = false;
  bool _hasLocationPermission = false;
  bool _hasLocationError = false;
  bool _isLocationLocked = true;
  double _heading = 0.0;
  DateTime? _lastFixAt;

  LatLng get currentLocation => _currentLocation;
  String get tileServerUrl => _tileServerUrl;
  bool get isLoadingLocation => _isLoadingLocation;
  bool get hasLocationPermission => _hasLocationPermission;
  bool get hasLocationError => _hasLocationError;
  bool get isLocationLocked => _isLocationLocked;
  double get heading => _heading;
  DateTime? get lastFixAt => _lastFixAt;

  MapGpsStatus get gpsStatus {
    if (_hasRecentFix) return MapGpsStatus.active;
    if (_hasLocationPermission || _isLoadingLocation) {
      return MapGpsStatus.acquiring;
    }
    return MapGpsStatus.unavailable;
  }

  bool get _hasRecentFix {
    final at = _lastFixAt;
    if (at == null) return false;
    return _now().difference(at) <= _freshFixWindow;
  }

  Future<void> initialize() async {
    if (_initialized) {
      return;
    }
    _initialized = true;

    await Future.wait([_loadSettings(), refreshLocation()]);
  }

  /// Re-attempts a fix after startup permission dialogs or app resume.
  ///
  /// Safe to call repeatedly; coalesces overlapping refreshes. No-op while a
  /// recording owns the durable GPS stream.
  Future<void> refreshLocation() {
    final inFlight = _refreshInFlight;
    if (inFlight != null) return inFlight;
    final future = _refreshLocation();
    _refreshInFlight = future.whenComplete(() {
      if (identical(_refreshInFlight, future)) {
        _refreshInFlight = null;
      }
    });
    return _refreshInFlight!;
  }

  Future<void> _loadSettings() async {
    _tileServerUrl = await _mapSettingsRepository.getTileServerUrl();
    notify();
  }

  Future<void> _refreshLocation() async {
    if (_recordingActive) {
      return;
    }

    _isLoadingLocation = true;
    _hasLocationError = false;
    notify();

    final serviceEnabled = await _locationService.isLocationServiceEnabled();
    if (!serviceEnabled) {
      _hasLocationPermission = false;
      _isLoadingLocation = false;
      _hasLocationError = true;
      notify();
      return;
    }

    var permission = await _locationService.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await _locationService.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      _hasLocationPermission = false;
      _isLoadingLocation = false;
      notify();
      return;
    }

    // OS grant is enough to show acquiring + start the stream even if the
    // first getCurrentPosition times out (common right after the permission
    // dialog closes).
    _hasLocationPermission = true;

    final position = await _locationService.getCurrentPosition();
    if (isDisposed || _recordingActive) {
      return;
    }

    if (position != null) {
      _applyPosition(position);
      _isLoadingLocation = false;
      notify();
      _startPositionUpdates();
      return;
    }

    _isLoadingLocation = false;
    notify();
    _startPositionUpdates();
  }

  void _startPositionUpdates() {
    if (_recordingActive) {
      return;
    }
    _positionSubscription?.cancel();
    _positionSubscription = _locationService.getPositionStream().listen(
      _handlePositionUpdate,
      onError: _handlePositionError,
    );
  }

  void _handlePositionUpdate(Position position) {
    _applyPosition(position);
    _hasLocationPermission = true;
    _hasLocationError = false;
    _isLoadingLocation = false;
    notify();
  }

  void _applyPosition(Position position) {
    _currentLocation = LatLng(position.latitude, position.longitude);
    _updateHeading(position);
    _lastFixAt = _now();
  }

  void _handlePositionError(Object error, StackTrace stackTrace) {
    // Keep OS permission truth; a transient stream error must not look like
    // "GPS never connected" forever.
    _hasLocationError = true;
    _isLoadingLocation = false;
    notify();
  }

  void _updateHeading(Position position) {
    if (position.heading.isNaN || position.heading < 0) {
      return;
    }
    _heading = position.heading;
  }

  void toggleLocationLock() {
    _isLocationLocked = !_isLocationLocked;
    notify();
  }

  void unlockLocation() {
    if (!_isLocationLocked) {
      return;
    }
    _isLocationLocked = false;
    notify();
  }

  /// Pauses or resumes the map position stream based on whether an activity
  /// recording is currently active.
  ///
  /// Call with [isRecording] = true when recording starts so the map no longer
  /// maintains its own GPS subscription (the native recorder owns the durable
  /// stream). Call with [isRecording] = false when recording stops to resume
  /// map position updates.
  void setRecordingActive(bool isRecording) {
    _recordingActive = isRecording;
    if (isRecording) {
      _positionSubscription?.cancel();
      _positionSubscription = null;
      return;
    }
    if (_positionSubscription == null && _hasLocationPermission) {
      _startPositionUpdates();
    } else if (!_hasLocationPermission) {
      unawaited(refreshLocation());
    }
  }

  /// Marks a recent fix from the activity recorder so the map GPS pill stays
  /// active while recording owns the GPS stream.
  void noteRecordingFix({DateTime? at}) {
    _lastFixAt = at ?? _now();
    _hasLocationPermission = true;
    _hasLocationError = false;
    notify();
  }

  @override
  void dispose() {
    _positionSubscription?.cancel();
    super.dispose();
  }
}
