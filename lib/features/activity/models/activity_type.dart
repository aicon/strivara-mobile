/// Canonical Strivara activity types (server IDs 1–47).
///
/// Source of truth: server `ACTIVITY_ID_TO_NAME`. Legacy mobile strings
/// (`run` / `ride` / `walk` / `hike` / `other`) still parse via [fromApiValue].
enum ActivityType {
  run(1, 'run'),
  trailRun(2, 'trail_run'),
  virtualRun(3, 'virtual_run'),
  ride(4, 'ride'),
  gravelRide(5, 'gravel_ride'),
  mtbRide(6, 'mtb_ride'),
  virtualRide(7, 'virtual_ride'),
  lapSwimming(8, 'lap_swimming'),
  openWaterSwimming(9, 'open_water_swimming'),
  /// Server name "Workout"; legacy API value was `other`.
  other(10, 'other'),
  walk(11, 'walk'),
  hike(12, 'hike'),
  rowing(13, 'rowing'),
  yoga(14, 'yoga'),
  alpineSki(15, 'alpine_ski'),
  nordicSki(16, 'nordic_ski'),
  snowboard(17, 'snowboard'),
  transition(18, 'transition'),
  strengthTraining(19, 'strength_training'),
  crossfit(20, 'crossfit'),
  tennis(21, 'tennis'),
  tableTennis(22, 'table_tennis'),
  badminton(23, 'badminton'),
  squash(24, 'squash'),
  racquetball(25, 'racquetball'),
  pickleball(26, 'pickleball'),
  commutingRide(27, 'commuting_ride'),
  indoorRide(28, 'indoor_ride'),
  mixedSurfaceRide(29, 'mixed_surface_ride'),
  windsurf(30, 'windsurf'),
  indoorWalk(31, 'indoor_walk'),
  standUpPaddling(32, 'stand_up_paddling'),
  surf(33, 'surf'),
  trackRun(34, 'track_run'),
  ebikeRide(35, 'ebike_ride'),
  ebikeMountainRide(36, 'ebike_mountain_ride'),
  iceSkate(37, 'ice_skate'),
  soccer(38, 'soccer'),
  padel(39, 'padel'),
  treadmill(40, 'treadmill'),
  cardioTraining(41, 'cardio_training'),
  kayaking(42, 'kayaking'),
  sailing(43, 'sailing'),
  snowShoeing(44, 'snow_shoeing'),
  inlineSkating(45, 'inline_skating'),
  hiit(46, 'hiit'),
  jumpRope(47, 'jump_rope');

  const ActivityType(this.id, this.apiValue);

  /// Server activity-type code (1–47).
  final int id;

  /// Stable string used in GPX / legacy prefs. New durable writes prefer
  /// [storageValue] (numeric id).
  final String apiValue;

  /// Value written to SQLite / session JSON going forward.
  String get storageValue => '$id';

  /// Alias for the server "Workout" type (id 10).
  static const ActivityType workout = ActivityType.other;

  /// Original five mobile types — still used by audio-interval settings UI.
  static const List<ActivityType> legacyCoreTypes = <ActivityType>[
    ActivityType.run,
    ActivityType.ride,
    ActivityType.walk,
    ActivityType.hike,
    ActivityType.other,
  ];

  /// Types enabled in the recording picker until the user customizes prefs.
  ///
  /// Order is intentional: bike first, then walk, hike, run, workout.
  static const List<ActivityType> defaultEnabledTypes = <ActivityType>[
    ActivityType.ride,
    ActivityType.walk,
    ActivityType.hike,
    ActivityType.run,
    ActivityType.other,
  ];

  /// Full catalog in enum declaration order (settings list fallback merge).
  static List<ActivityType> get catalogOrder => List<ActivityType>.unmodifiable(
    values,
  );

  /// Default settings/picker order: [defaultEnabledTypes] then the rest.
  static List<ActivityType> get defaultOrder {
    final preferred = {for (final type in defaultEnabledTypes) type.id};
    return List<ActivityType>.unmodifiable([
      ...defaultEnabledTypes,
      for (final type in values)
        if (!preferred.contains(type.id)) type,
    ]);
  }

  static final Map<int, ActivityType> _byId = {
    for (final type in values) type.id: type,
  };

  static final Map<String, ActivityType> _byApiValue = {
    for (final type in values) type.apiValue: type,
  };

  static ActivityType? fromId(int id) => _byId[id];

  /// Parses a stored or wire value: numeric id (`"4"`), legacy string
  /// (`run`/`other`), or [apiValue] snake_case.
  static ActivityType fromApiValue(String? value) {
    if (value == null || value.isEmpty) {
      return ActivityType.other;
    }
    final trimmed = value.trim();
    final asInt = int.tryParse(trimmed);
    if (asInt != null) {
      return fromId(asInt) ?? ActivityType.other;
    }
    final lower = trimmed.toLowerCase();
    final byApi = _byApiValue[lower];
    if (byApi != null) {
      return byApi;
    }
    // Server display names (e.g. "Trail run", "E-Bike ride").
    final byName = _fromServerName(lower);
    if (byName != null) {
      return byName;
    }
    return ActivityType.other;
  }

  static ActivityType? _fromServerName(String lower) {
    const names = <String, ActivityType>{
      'run': ActivityType.run,
      'trail run': ActivityType.trailRun,
      'virtual run': ActivityType.virtualRun,
      'ride': ActivityType.ride,
      'gravel ride': ActivityType.gravelRide,
      'mtb ride': ActivityType.mtbRide,
      'virtual ride': ActivityType.virtualRide,
      'lap swimming': ActivityType.lapSwimming,
      'open water swimming': ActivityType.openWaterSwimming,
      'workout': ActivityType.other,
      'walk': ActivityType.walk,
      'hike': ActivityType.hike,
      'rowing': ActivityType.rowing,
      'yoga': ActivityType.yoga,
      'alpine ski': ActivityType.alpineSki,
      'nordic ski': ActivityType.nordicSki,
      'snowboard': ActivityType.snowboard,
      'transition': ActivityType.transition,
      'strength training': ActivityType.strengthTraining,
      'crossfit': ActivityType.crossfit,
      'tennis': ActivityType.tennis,
      'tabletennis': ActivityType.tableTennis,
      'table tennis': ActivityType.tableTennis,
      'badminton': ActivityType.badminton,
      'squash': ActivityType.squash,
      'racquetball': ActivityType.racquetball,
      'pickleball': ActivityType.pickleball,
      'commuting ride': ActivityType.commutingRide,
      'indoor ride': ActivityType.indoorRide,
      'mixed surface ride': ActivityType.mixedSurfaceRide,
      'windsurf': ActivityType.windsurf,
      'indoor walking': ActivityType.indoorWalk,
      'stand up paddling': ActivityType.standUpPaddling,
      'surf': ActivityType.surf,
      'track run': ActivityType.trackRun,
      'e-bike ride': ActivityType.ebikeRide,
      'e-mountain bike ride': ActivityType.ebikeMountainRide,
      'ice skate': ActivityType.iceSkate,
      'soccer': ActivityType.soccer,
      'padel': ActivityType.padel,
      'treadmill': ActivityType.treadmill,
      'cardio training': ActivityType.cardioTraining,
      'kayaking': ActivityType.kayaking,
      'sailing': ActivityType.sailing,
      'snow shoeing': ActivityType.snowShoeing,
      'inline skating': ActivityType.inlineSkating,
      'hiit': ActivityType.hiit,
      'jump rope': ActivityType.jumpRope,
    };
    return names[lower];
  }
}

/// Lucide-inspired icon groups from the server frontend (for AdaptiveIcon map).
enum ActivityTypeIconGroup {
  footprints,
  bike,
  waves,
  sailboat,
  wind,
  mountainSnow,
  snowflake,
  dumbbell,
  activity,
}
