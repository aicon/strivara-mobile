import 'package:strivara/core/utils/platform_utils.dart';
import 'package:strivara/shared/adaptive/adaptive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() {
    PlatformUtils.debugIsApplePlatformOverride = false;
  });

  tearDown(PlatformUtils.debugResetOverrides);

  testWidgets('AdaptiveBottomNavigation switches material tabs', (
    tester,
  ) async {
    final changed = <int>[];
    await tester.pumpWidget(
      AdaptiveApp(
        title: 'Test',
        home: AdaptiveBottomNavigation(
          initialIndex: 0,
          onTabChanged: changed.add,
          tabs: [
            AdaptiveTab(
              routeName: '/map',
              label: 'Map',
              materialIcon: Icons.map,
              cupertinoIcon: Icons.map,
              builder: (_) => const Center(child: Text('Map page')),
            ),
            AdaptiveTab(
              routeName: '/settings',
              label: 'Settings',
              materialIcon: Icons.settings,
              cupertinoIcon: Icons.settings,
              builder: (_) => const Center(child: Text('Settings page')),
            ),
          ],
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Map page'), findsOneWidget);
    expect(find.text('Settings page'), findsNothing);
    expect(changed, contains(0));

    await tester.tap(find.text('Settings'));
    await tester.pump();

    expect(find.text('Map page'), findsNothing);
    expect(find.text('Settings page'), findsOneWidget);
    expect(changed.last, 1);
  });
}
