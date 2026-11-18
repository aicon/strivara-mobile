import 'package:strivara/features/health/controllers/health_sync_controller.dart';
import 'package:strivara/features/health/models/health_authorization_status.dart';
import 'package:strivara/features/health/models/health_data_access_details.dart';
import 'package:strivara/features/health/screens/health_access_screen.dart';
import 'package:strivara/l10n/app_localizations_en.dart';
import 'package:strivara/shared/adaptive/adaptive.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes/fake_health_sync_service.dart';

void main() {
  final l10n = AppLocalizationsEn();

  testWidgets(
    'shows individual Health Connect access states and reviews them',
    (tester) async {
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

      expect(find.text(l10n.healthAccessWorkouts), findsOneWidget);
      expect(find.text(l10n.healthAccessWorkoutRoutes), findsOneWidget);
      expect(find.text(l10n.healthAccessHeartRate), findsOneWidget);
      expect(find.text(l10n.healthAccessDistance), findsOneWidget);
      expect(find.text(l10n.healthAccessCalories), findsOneWidget);
      expect(find.text(l10n.healthAccessSteps), findsOneWidget);
      expect(find.text(l10n.healthAccessAllowed), findsNWidgets(5));
      expect(find.text(l10n.healthAccessNeedsAttention), findsOneWidget);
      expect(find.text(l10n.healthAccessSystemManagedNotice), findsNothing);

      await _tapVisible(tester, find.text(l10n.healthAccessReview));
      await _pumpHealthAccess(tester);

      expect(service.openHealthConnectSettingsCallCount, 1);
      expect(service.requestAccessCallCount, 0);
    },
  );

  testWidgets('does not claim individual HealthKit read grants', (
    tester,
  ) async {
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

    expect(find.text(l10n.healthAccessManagedBySystem), findsNWidgets(6));
    expect(find.text(l10n.healthAccessSystemManagedNotice), findsOneWidget);
    expect(find.text(l10n.healthAccessAllowed), findsNothing);

    await _tapVisible(tester, find.text(l10n.healthAccessReviewIos));
    await tester.pump();

    expect(find.text(l10n.healthAccessReviewIosInstructions), findsOneWidget);
    expect(service.requestAccessCallCount, 0);
  });

  testWidgets('disconnects health data after confirmation', (tester) async {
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

    await _tapVisible(tester, find.text(l10n.healthAccessDisconnect));
    await tester.pumpAndSettle();
    expect(find.text(l10n.healthAccessDisconnectTitle), findsOneWidget);

    await tester.tap(find.text(l10n.healthAccessDisconnect).last);
    await tester.pumpAndSettle();

    expect(service.disconnectCallCount, 1);
  });
}

Future<void> _pumpHealthAccess(WidgetTester tester) async {
  await tester.pump();
  await tester.pump();
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  // Longer requested-data list pushes actions below the fold in tests.
  await tester.drag(find.byType(ListView), const Offset(0, -600));
  await tester.pumpAndSettle();
  await tester.tap(finder);
}
