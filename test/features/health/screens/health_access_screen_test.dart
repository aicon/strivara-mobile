import 'package:strivara/features/health/controllers/health_sync_controller.dart';
import 'package:strivara/features/health/models/health_authorization_status.dart';
import 'package:strivara/features/health/models/health_data_access_details.dart';
import 'package:strivara/features/health/screens/health_access_screen.dart';
import 'package:strivara/l10n/app_localizations_en.dart';
import 'package:strivara/shared/adaptive/adaptive.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes/fake_health_sync_service.dart';

void main() {
  final l10n = AppLocalizationsEn();

  testWidgets(
    'Android shows a single Health Connect open control and opens HC for app',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      try {
        final service = FakeHealthSyncService(
          authStatus: HealthAuthorizationStatus.granted,
          accessDetailsValue: const HealthDataAccessDetails(
            canInspectIndividualPermissions: true,
          ),
        );
        final controller = HealthSyncController(service: service);
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          AdaptiveApp(
            title: 'Test',
            home: HealthAccessScreen(controller: controller),
          ),
        );
        await _pumpHealthAccess(tester);

        expect(find.text(l10n.healthAccessOpenHealthConnect), findsOneWidget);
        expect(find.text(l10n.healthAccessDisconnect), findsNothing);
        expect(find.text(l10n.healthAccessReview), findsNothing);

        await tester.tap(find.text(l10n.healthAccessOpenHealthConnect));
        await _pumpHealthAccess(tester);

        // Already granted: skip the permission prompt, still open HC settings.
        expect(service.requestAccessCallCount, 0);
        expect(service.openHealthConnectSettingsCallCount, 1);
        expect(service.disconnectCallCount, 0);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    },
  );

  testWidgets(
    'Android requests access then opens HC when not yet granted',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      try {
        final service = FakeHealthSyncService(
          authStatus: HealthAuthorizationStatus.notDetermined,
          accessDetailsValue: const HealthDataAccessDetails(
            canInspectIndividualPermissions: true,
          ),
        );
        final controller = HealthSyncController(service: service);
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          AdaptiveApp(
            title: 'Test',
            home: HealthAccessScreen(controller: controller),
          ),
        );
        await _pumpHealthAccess(tester);

        await tester.tap(find.text(l10n.healthAccessOpenHealthConnect));
        await _pumpHealthAccess(tester);

        expect(service.requestAccessCallCount, 1);
        expect(service.openHealthConnectSettingsCallCount, 1);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    },
  );

  testWidgets('iOS shows HealthKit review instructions only', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      final service = FakeHealthSyncService(
        authStatus: HealthAuthorizationStatus.granted,
      );
      final controller = HealthSyncController(service: service);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        AdaptiveApp(
          title: 'Test',
          home: HealthAccessScreen(controller: controller),
        ),
      );
      await _pumpHealthAccess(tester);

      expect(find.text(l10n.healthAccessReviewIos), findsOneWidget);
      expect(find.text(l10n.healthAccessOpenHealthConnect), findsNothing);
      expect(find.text(l10n.healthAccessDisconnect), findsNothing);

      await tester.tap(find.text(l10n.healthAccessReviewIos));
      await tester.pump();

      expect(find.text(l10n.healthAccessReviewIosInstructions), findsOneWidget);
      expect(service.requestAccessCallCount, 0);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets(
    'Android displays read and write permission status breakdown',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      try {
        final service = FakeHealthSyncService(
          authStatus: HealthAuthorizationStatus.granted,
          accessDetailsValue: const HealthDataAccessDetails(
            canInspectIndividualPermissions: true,
            workouts: HealthDataAccessStatus.allowed,
            workoutRoutes: HealthDataAccessStatus.needsAttention,
            heartRate: HealthDataAccessStatus.allowed,
            distance: HealthDataAccessStatus.allowed,
            calories: HealthDataAccessStatus.allowed,
            steps: HealthDataAccessStatus.allowed,
            writeWorkouts: HealthDataAccessStatus.allowed,
            writeWorkoutRoutes: HealthDataAccessStatus.needsAttention,
          ),
        );
        final controller = HealthSyncController(service: service);
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          AdaptiveApp(
            title: 'Test',
            home: HealthAccessScreen(controller: controller),
          ),
        );
        await _pumpHealthAccess(tester);

        expect(find.text(l10n.healthAccessReadPermissions), findsOneWidget);
        expect(find.text(l10n.healthAccessWorkouts), findsOneWidget);
        expect(find.text(l10n.healthAccessWorkoutRoutes), findsOneWidget);
        expect(find.text(l10n.healthAccessHeartRate), findsOneWidget);
        expect(find.text(l10n.healthAccessDistance), findsOneWidget);

        await tester.scrollUntilVisible(
          find.text(l10n.healthAccessWriteWorkoutRoutes),
          200,
        );
        expect(find.text(l10n.healthAccessWritePermissions), findsOneWidget);
        expect(find.text(l10n.healthAccessWriteWorkouts), findsOneWidget);
        expect(find.text(l10n.healthAccessWriteWorkoutRoutes), findsOneWidget);
        expect(find.text(l10n.healthAccessAllowed), findsWidgets);
        expect(find.text(l10n.healthAccessNeedsAttention), findsWidgets);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    },
  );

  testWidgets(
    'iOS hides individual read/write permission sections and shows system-managed notice',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      try {
        final service = FakeHealthSyncService(
          authStatus: HealthAuthorizationStatus.granted,
          accessDetailsValue: const HealthDataAccessDetails.systemManaged(),
        );
        final controller = HealthSyncController(service: service);
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          AdaptiveApp(
            title: 'Test',
            home: HealthAccessScreen(controller: controller),
          ),
        );
        await _pumpHealthAccess(tester);

        expect(find.text(l10n.healthAccessReadPermissions), findsNothing);
        expect(find.text(l10n.healthAccessWritePermissions), findsNothing);
        expect(find.text(l10n.healthAccessWriteWorkouts), findsNothing);
        expect(find.text(l10n.healthAccessWriteWorkoutRoutes), findsNothing);
        expect(find.text(l10n.healthAccessSystemManagedNotice), findsOneWidget);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    },
  );
}

Future<void> _pumpHealthAccess(WidgetTester tester) async {
  await tester.pump();
  await tester.pump();
}
