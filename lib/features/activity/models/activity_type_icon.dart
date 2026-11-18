import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:strivara/features/activity/models/activity_type.dart';
import 'package:strivara/shared/adaptive/adaptive.dart';
import 'package:material_ui/material_ui.dart';

/// Maps each [ActivityType] to a Lucide-aligned [ActivityTypeIconGroup], then
/// to Material + Cupertino glyphs for the picker/settings UI.
extension ActivityTypeIcons on ActivityType {
  ActivityTypeIconGroup get iconGroup {
    return switch (this) {
      ActivityType.run ||
      ActivityType.trailRun ||
      ActivityType.virtualRun ||
      ActivityType.walk ||
      ActivityType.hike ||
      ActivityType.indoorWalk ||
      ActivityType.trackRun ||
      ActivityType.treadmill ||
      ActivityType.snowShoeing =>
        ActivityTypeIconGroup.footprints,
      ActivityType.ride ||
      ActivityType.gravelRide ||
      ActivityType.mtbRide ||
      ActivityType.virtualRide ||
      ActivityType.commutingRide ||
      ActivityType.indoorRide ||
      ActivityType.mixedSurfaceRide ||
      ActivityType.ebikeRide ||
      ActivityType.ebikeMountainRide =>
        ActivityTypeIconGroup.bike,
      ActivityType.lapSwimming ||
      ActivityType.openWaterSwimming ||
      ActivityType.rowing ||
      ActivityType.kayaking ||
      ActivityType.standUpPaddling ||
      ActivityType.surf =>
        ActivityTypeIconGroup.waves,
      ActivityType.sailing => ActivityTypeIconGroup.sailboat,
      ActivityType.windsurf => ActivityTypeIconGroup.wind,
      ActivityType.alpineSki ||
      ActivityType.nordicSki ||
      ActivityType.snowboard =>
        ActivityTypeIconGroup.mountainSnow,
      ActivityType.iceSkate || ActivityType.inlineSkating =>
        ActivityTypeIconGroup.snowflake,
      ActivityType.tennis ||
      ActivityType.tableTennis ||
      ActivityType.badminton ||
      ActivityType.squash ||
      ActivityType.racquetball ||
      ActivityType.pickleball ||
      ActivityType.padel ||
      ActivityType.strengthTraining ||
      ActivityType.crossfit ||
      ActivityType.hiit ||
      ActivityType.jumpRope ||
      ActivityType.cardioTraining ||
      ActivityType.yoga =>
        ActivityTypeIconGroup.dumbbell,
      ActivityType.other ||
      ActivityType.transition ||
      ActivityType.soccer =>
        ActivityTypeIconGroup.activity,
    };
  }

  AdaptiveIcon get adaptiveIcon {
    return switch (iconGroup) {
      ActivityTypeIconGroup.footprints => const AdaptiveIcon(
        materialIcon: Icons.directions_run,
        cupertinoIcon: CupertinoIcons.person_fill,
        size: 20,
      ),
      ActivityTypeIconGroup.bike => const AdaptiveIcon(
        materialIcon: Icons.directions_bike,
        cupertinoIcon: CupertinoIcons.car_detailed,
        size: 20,
      ),
      ActivityTypeIconGroup.waves => const AdaptiveIcon(
        materialIcon: Icons.pool,
        cupertinoIcon: CupertinoIcons.drop_fill,
        size: 20,
      ),
      ActivityTypeIconGroup.sailboat => const AdaptiveIcon(
        materialIcon: Icons.sailing,
        cupertinoIcon: CupertinoIcons.paperplane_fill,
        size: 20,
      ),
      ActivityTypeIconGroup.wind => const AdaptiveIcon(
        materialIcon: Icons.air,
        cupertinoIcon: CupertinoIcons.cloud_fill,
        size: 20,
      ),
      ActivityTypeIconGroup.mountainSnow => const AdaptiveIcon(
        materialIcon: Icons.downhill_skiing,
        cupertinoIcon: CupertinoIcons.snow,
        size: 20,
      ),
      ActivityTypeIconGroup.snowflake => const AdaptiveIcon(
        materialIcon: Icons.ice_skating,
        cupertinoIcon: CupertinoIcons.snow,
        size: 20,
      ),
      ActivityTypeIconGroup.dumbbell => const AdaptiveIcon(
        materialIcon: Icons.fitness_center,
        cupertinoIcon: CupertinoIcons.flame_fill,
        size: 20,
      ),
      ActivityTypeIconGroup.activity => const AdaptiveIcon(
        materialIcon: Icons.sports,
        cupertinoIcon: CupertinoIcons.sportscourt_fill,
        size: 20,
      ),
    };
  }
}
