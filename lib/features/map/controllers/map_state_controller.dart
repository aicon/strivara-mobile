import 'dart:async';

import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:strivara/core/constants/map_constants.dart';
import 'package:strivara/core/services/location_service.dart';
import 'package:strivara/features/map/repositories/map_settings_repository.dart';
import 'package:strivara/shared/state/safe_notifier.dart';

class MapStateController extends SafeNotifier {
  MapStateController({
    required this._locationService,
    required MapSettingsRepository mapSettingsRepository,
  }) : _mapSettingsRepository = mapSettingsRepository;

  final LocationService _locationService;
  final MapSettingsRepository _mapSettingsRepository;

  StreamSubscription<Position>? _positionSubscription;
  Future<void>? _restartTail;
  Future<void>? _ensureInFlight;
  bool _ensureAgain = false;
  int _streamGeneration = 0;
  bool _initialized = false;
  bool _recordingActive = false;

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

  LatLng get currentLocation => _currentLocation;
  String get tileServerUrl => _tileServerUrl;
  bool get isLoadingLocation => _isLoadingLocation;
  bool get hasLocationPermission => _hasLocationPermission;
  bool get hasLocationError => _hasLocationError;
  bool get isLocationLocked => _isLocationLocked;
  double get heading => _heading;

  Future<void> initialize() async {
    if (_initialized) {
      return;
    }
    _initialized = true;

    await Future.wait([_loadSettings(), ensureLocationUpdates()]);
  }

  /// Starts one position stream when location is allowed.
  ///
  /// A one-shot fix is not required. Android's fused client stays silent for
  /// the rest of the process if a timed one-shot cancels it, and the startup
  /// permission dialog can outlive that one-shot. The first stream event is
  /// the fix that clears the map spinner.
  Future<void> ensureLocationUpdates() {
    if (isDisposed || _recordingActive || _positionSubscription != null) {
      return Future<void>.value();
    }
    final inFlight = _ensureInFlight;
    if (inFlight != null) {
      _ensureAgain = true;
      return inFlight;
    }
    final future = _runEnsure();
    _ensureInFlight = future;
    future.whenComplete(() {
      if (identical(_ensureInFlight, future)) {
        _ensureInFlight = null;
      }
    });
    return future;
  }

  /// Called when the activity reports the startup permission dialog result.
  Future<void> onLocationPermissionResult(bool granted) {
    if (isDisposed) {
      return Future<void>.value();
    }
    if (!granted) {
      _dropStream();
      _showUnavailable(error: false);
      return _restartTail ?? Future<void>.value();
    }
    if (_recordingActive) {
      return Future<void>.value();
    }
    return ensureLocationUpdates();
  }

  /// Called when the app returns to the foreground, including from Settings.
  Future<void> onAppResumed() {
    if (isDisposed || _recordingActive || _positionSubscription != null) {
      return Future<void>.value();
    }
    return ensureLocationUpdates();
  }

  Future<void> _loadSettings() async {
    _tileServerUrl = await _mapSettingsRepository.getTileServerUrl();
    notify();
  }

  Future<void> _runEnsure() async {
    do {
      _ensureAgain = false;
      await _ensureBody();
    } while (_ensureAgain &&
        _positionSubscription == null &&
        !isDisposed &&
        !_recordingActive);
  }

  Future<void> _ensureBody() async {
    await _awaitStreamIdle();
    if (!_canListen) {
      return;
    }

    final enabled = await _locationService.isLocationServiceEnabled();
    if (!_canListen) {
      return;
    }
    if (!enabled) {
      _showUnavailable(error: true);
      return;
    }

    final permission = await _locationService.checkPermission();
    if (!_canListen) {
      return;
    }
    final granted =
        permission == LocationPermission.always ||
        permission == LocationPermission.whileInUse;
    if (!granted) {
      // The activity owns the permission dialog. Asking again here races it
      // and leaves the one-shot future pending for the process lifetime.
      _showUnavailable(error: false);
      return;
    }

    if (_positionSubscription != null) {
      return;
    }
    _hasLocationPermission = true;
    _hasLocationError = false;
    _isLoadingLocation = true;
    notify();
    _startPositionUpdates();
  }

  bool get _canListen => !isDisposed && !_recordingActive;

  Future<void> _awaitStreamIdle() async {
    final pending = _restartTail;
    if (pending != null) {
      await pending;
    }
  }

  void _startPositionUpdates() {
    if (!_canListen || _positionSubscription != null) {
      return;
    }
    final generation = _streamGeneration;
    _positionSubscription = _locationService.getPositionStream().listen(
      (position) {
        if (generation != _streamGeneration || isDisposed) {
          return;
        }
        _handlePositionUpdate(position);
      },
      onError: (Object error, StackTrace stackTrace) {
        if (generation != _streamGeneration || isDisposed) {
          return;
        }
        _handlePositionError(error, stackTrace);
      },
    );
  }

  void _handlePositionUpdate(Position position) {
    _currentLocation = LatLng(position.latitude, position.longitude);
    _updateHeading(position);
    _hasLocationPermission = true;
    _hasLocationError = false;
    _isLoadingLocation = false;
    notify();
  }

  void _handlePositionError(Object error, StackTrace stackTrace) {
    _dropStream();
    _hasLocationPermission = false;
    _hasLocationError = true;
    _isLoadingLocation = false;
    notify();
  }

  void _showUnavailable({required bool error}) {
    _hasLocationPermission = false;
    _hasLocationError = error;
    _isLoadingLocation = false;
    notify();
  }

  void _dropStream() {
    _streamGeneration++;
    final subscription = _positionSubscription;
    _positionSubscription = null;
    if (subscription == null) {
      return;
    }
    final previous = _restartTail ?? Future<void>.value();
    _restartTail = previous.then((_) => subscription.cancel());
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
  /// map position updates. The previous subscription is cancelled before a new
  /// one starts, because the Android plugin keeps a single position stream.
  Future<void> setRecordingActive(bool isRecording) {
    if (isRecording) {
      if (_recordingActive && _positionSubscription == null) {
        return _restartTail ?? Future<void>.value();
      }
      _recordingActive = true;
      _dropStream();
      if (_isLoadingLocation) {
        _isLoadingLocation = false;
        notify();
      }
      return _restartTail ?? Future<void>.value();
    }
    final wasRecording = _recordingActive;
    _recordingActive = false;
    if (_positionSubscription != null) {
      return Future<void>.value();
    }
    // A denied or disabled fix notifies listeners, and the map echoes that
    // back into this method. Only a recording hand-off or an already granted
    // session may open the stream; otherwise the echo never ends.
    if (!wasRecording && !_hasLocationPermission) {
      return Future<void>.value();
    }
    return ensureLocationUpdates();
  }

  @override
  void dispose() {
    _streamGeneration++;
    _positionSubscription?.cancel();
    _positionSubscription = null;
    super.dispose();
  }
}
