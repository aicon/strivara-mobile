import 'package:flutter/foundation.dart';

/// Soft tab switcher for the root [AdaptiveBottomNavigation].
///
/// Used by the home widget Finish / open-map deep links to land on the Map tab
/// without a full route replace.
class AppTabController extends ChangeNotifier {
  AppTabController({int initialIndex = 0}) : _index = initialIndex;

  int _index;

  int get index => _index;

  void select(int index) {
    if (_index == index) return;
    _index = index;
    notifyListeners();
  }

  void goToMap() => select(1);
}
