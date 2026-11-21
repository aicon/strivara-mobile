import 'package:strivara/core/utils/platform_utils.dart';
import 'package:strivara/shared/adaptive/adaptive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

const _tabBarLight = Color(0xFFF2F2FB);
const _tabBarDark = Color(0xFF18181A);
const _dividerLight = Color(0xFFC7E3EE);
const _dividerDark = Color(0xFF214E63);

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

  Future<void> _pumpTabs(WidgetTester tester, Brightness brightness) async {
    tester.platformDispatcher.platformBrightnessTestValue = brightness;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final inset = 48.0 * tester.view.devicePixelRatio;
    tester.view.viewPadding = FakeViewPadding(bottom: inset);
    tester.view.padding = FakeViewPadding(bottom: inset);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      AdaptiveApp(
        title: 'Test',
        home: AdaptiveBottomNavigation(
          tabs: [
            AdaptiveTab(
              routeName: '/map',
              label: 'Map',
              materialIcon: Icons.map,
              cupertinoIcon: Icons.map,
              builder: (_) => const SizedBox.shrink(),
            ),
            AdaptiveTab(
              routeName: '/settings',
              label: 'Settings',
              materialIcon: Icons.settings,
              cupertinoIcon: Icons.settings,
              builder: (_) => const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('light row fill, both dividers, inset kept out of the row', (
    tester,
  ) async {
    await _pumpTabs(tester, Brightness.light);
    expect(
      tester
          .widget<ColoredBox>(find.byKey(const ValueKey('strivara-tab-divider-top')))
          .color,
      _dividerLight,
    );
    expect(
      tester
          .widget<ColoredBox>(
            find.byKey(const ValueKey('strivara-tab-divider-bottom')),
          )
          .color,
      _dividerLight,
    );
    expect(
      tester.widget<BottomNavigationBar>(find.byType(BottomNavigationBar)).backgroundColor,
      _tabBarLight,
    );
    expect(
      tester.getSize(find.byKey(const ValueKey('strivara-system-inset'))).height,
      48,
    );
    expect(
      tester
          .widget<ColoredBox>(find.byKey(const ValueKey('strivara-system-inset')))
          .color,
      _tabBarLight,
    );
    expect(
      tester.getSize(find.byType(BottomNavigationBar)).height,
      inInclusiveRange(56, 64),
    );
  });

  testWidgets('dark row fill and both dividers', (tester) async {
    await _pumpTabs(tester, Brightness.dark);
    expect(
      tester
          .widget<ColoredBox>(find.byKey(const ValueKey('strivara-tab-divider-top')))
          .color,
      _dividerDark,
    );
    expect(
      tester
          .widget<ColoredBox>(
            find.byKey(const ValueKey('strivara-tab-divider-bottom')),
          )
          .color,
      _dividerDark,
    );
    expect(
      tester.widget<BottomNavigationBar>(find.byType(BottomNavigationBar)).backgroundColor,
      _tabBarDark,
    );
    expect(
      tester
          .widget<ColoredBox>(find.byKey(const ValueKey('strivara-system-inset')))
          .color,
      _tabBarDark,
    );
  });
}
