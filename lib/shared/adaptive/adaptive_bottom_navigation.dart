import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:strivara/core/constants/ui_constants.dart';
import 'package:strivara/core/navigation/app_tab_controller.dart';
import 'package:strivara/core/utils/platform_utils.dart';

/// Fill of the native 3-item Strivara row only. Not a theme token, and not
/// applied to the Android system navigation bar.
const _strivaraTabBarLight = Color(0xFFF2F2FB);
const _strivaraTabBarDark = Color(0xFF18181A);

/// Hairlines that belong to that row: above it (under the WebView menu) and
/// below it (above the Android system inset). Not [DividerTheme].
const _strivaraTabDividerLight = Color(0xFFC7E3EE);
const _strivaraTabDividerDark = Color(0xFF214E63);

class AdaptiveTab {
  const AdaptiveTab({
    required this.routeName,
    required this.label,
    required this.materialIcon,
    required this.cupertinoIcon,
    required this.builder,
  });

  final String routeName;
  final String label;
  final IconData materialIcon;
  final IconData cupertinoIcon;
  final WidgetBuilder builder;
}

class AdaptiveBottomNavigation extends StatefulWidget {
  const AdaptiveBottomNavigation({
    super.key,
    required this.tabs,
    this.initialIndex = 0,
    this.onTabChanged,
    this.tabController,
  });

  final List<AdaptiveTab> tabs;

  /// Initial selected tab (default 0 = Strivara home).
  final int initialIndex;

  /// Fired whenever the selected tab index changes (Material or Cupertino).
  final ValueChanged<int>? onTabChanged;

  /// Optional external tab driver (e.g. home-widget deep links → Map).
  final AppTabController? tabController;

  @override
  State<AdaptiveBottomNavigation> createState() =>
      _AdaptiveBottomNavigationState();
}

class _AdaptiveBottomNavigationState extends State<AdaptiveBottomNavigation> {
  late int _currentIndex;
  CupertinoTabController? _cupertinoController;

  @override
  void initState() {
    super.initState();
    final initial = widget.tabController?.index ?? widget.initialIndex;
    _currentIndex = initial.clamp(0, widget.tabs.length - 1);
    if (PlatformUtils.isApplePlatform) {
      _cupertinoController = CupertinoTabController(initialIndex: _currentIndex)
        ..addListener(_onCupertinoIndexChanged);
    }
    widget.tabController?.addListener(_onExternalTabChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.onTabChanged?.call(_currentIndex);
      widget.tabController?.select(_currentIndex);
    });
  }

  @override
  void didUpdateWidget(covariant AdaptiveBottomNavigation oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tabController != widget.tabController) {
      oldWidget.tabController?.removeListener(_onExternalTabChanged);
      widget.tabController?.addListener(_onExternalTabChanged);
      _onExternalTabChanged();
    }
  }

  @override
  void dispose() {
    widget.tabController?.removeListener(_onExternalTabChanged);
    _cupertinoController?.removeListener(_onCupertinoIndexChanged);
    _cupertinoController?.dispose();
    super.dispose();
  }

  void _onExternalTabChanged() {
    final controller = widget.tabController;
    if (controller == null) return;
    final index = controller.index.clamp(0, widget.tabs.length - 1);
    if (index == _currentIndex) return;
    if (PlatformUtils.isApplePlatform) {
      _cupertinoController?.index = index;
    } else {
      setState(() => _currentIndex = index);
      widget.onTabChanged?.call(index);
    }
  }

  void _onCupertinoIndexChanged() {
    final index = _cupertinoController?.index ?? _currentIndex;
    if (index == _currentIndex) return;
    setState(() => _currentIndex = index);
    widget.onTabChanged?.call(index);
    widget.tabController?.select(index);
  }

  void _selectMaterialIndex(int index) {
    if (index == _currentIndex) return;
    setState(() => _currentIndex = index);
    widget.onTabChanged?.call(index);
    widget.tabController?.select(index);
  }

  @override
  Widget build(BuildContext context) {
    if (PlatformUtils.isApplePlatform) {
      return CupertinoTabScaffold(
        controller: _cupertinoController,
        tabBar: CupertinoTabBar(
          height: UIConstants.tabBarHeight,
          items: [
            for (final tab in widget.tabs)
              BottomNavigationBarItem(
                icon: Padding(
                  padding: const EdgeInsets.only(top: UIConstants.paddingSmall),
                  child: Icon(tab.cupertinoIcon),
                ),
                label: tab.label,
              ),
          ],
        ),
        tabBuilder: (context, index) {
          return CupertinoTabView(
            builder: (context) => widget.tabs[index].builder(context),
          );
        },
      );
    }

    final isLight = Theme.of(context).brightness == Brightness.light;
    final barColor = isLight ? _strivaraTabBarLight : _strivaraTabBarDark;
    final dividerColor = isLight
        ? _strivaraTabDividerLight
        : _strivaraTabDividerDark;
    // Scaffold leaves viewPadding on the bottomNavigationBar slot. Count it
    // once here, below the row. The inset is painted with the same fill as
    // the row so the 3-button area is not the system contrast scrim.
    final systemInset = MediaQuery.viewPaddingOf(context).bottom;
    final barMediaQuery = MediaQuery.of(context)
        .removeViewPadding(removeBottom: true)
        .removePadding(removeBottom: true);

    Widget divider(Key key) => ColoredBox(
      key: key,
      color: dividerColor,
      child: const SizedBox(width: double.infinity, height: 1),
    );

    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: [
          for (final tab in widget.tabs)
            KeyedSubtree(
              key: PageStorageKey(tab.routeName),
              child: tab.builder(context),
            ),
        ],
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          divider(const ValueKey('strivara-tab-divider-top')),
          MediaQuery(
            data: barMediaQuery,
            child: BottomNavigationBar(
              elevation: 0,
              backgroundColor: barColor,
              currentIndex: _currentIndex,
              onTap: _selectMaterialIndex,
              items: [
                for (final tab in widget.tabs)
                  BottomNavigationBarItem(
                    icon: Icon(tab.materialIcon),
                    label: tab.label,
                  ),
              ],
            ),
          ),
          divider(const ValueKey('strivara-tab-divider-bottom')),
          ColoredBox(
            key: const ValueKey('strivara-system-inset'),
            color: barColor,
            child: SizedBox(width: double.infinity, height: systemInset),
          ),
        ],
      ),
    );
  }
}
