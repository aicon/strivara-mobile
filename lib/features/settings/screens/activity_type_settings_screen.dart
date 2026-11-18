import 'dart:async';

import 'package:strivara/core/services/app_scope.dart';
import 'package:strivara/features/activity/models/activity_type.dart';
import 'package:strivara/features/activity/models/activity_type_icon.dart';
import 'package:strivara/features/activity/repositories/activity_type_settings_repository.dart';
import 'package:strivara/features/activity/widgets/activity_type_label.dart';
import 'package:strivara/l10n/app_localizations.dart';
import 'package:strivara/shared/adaptive/adaptive.dart';
import 'package:material_ui/material_ui.dart';

/// Enable/disable activity types and drag to reorder the recording picker.
class ActivityTypeSettingsScreen extends StatefulWidget {
  const ActivityTypeSettingsScreen({super.key, this.repository});

  final ActivityTypeSettingsRepository? repository;

  @override
  State<ActivityTypeSettingsScreen> createState() =>
      _ActivityTypeSettingsScreenState();
}

class _ActivityTypeSettingsScreenState
    extends State<ActivityTypeSettingsScreen> {
  late final ActivityTypeSettingsRepository _repository;
  List<ActivityType> _order = ActivityType.defaultOrder;
  Set<int> _enabled = {
    for (final type in ActivityType.defaultEnabledTypes) type.id,
  };
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    final services = AppScope.servicesOf(context, listen: false);
    _repository = widget.repository ?? services.activityTypeSettings;
    unawaited(_load());
  }

  Future<void> _load() async {
    final order = await _repository.orderedTypes();
    final enabled = await _repository.enabledIdSet();
    if (!mounted) {
      return;
    }
    setState(() {
      _order = order;
      _enabled = enabled;
      _loading = false;
    });
  }

  Future<void> _toggle(ActivityType type, bool enabled) async {
    setState(() {
      if (enabled) {
        _enabled.add(type.id);
      } else {
        _enabled.remove(type.id);
      }
    });
    await _repository.setEnabled(type, enabled);
  }

  Future<void> _reorder(int oldIndex, int newIndex) async {
    setState(() {
      var target = newIndex;
      if (target > oldIndex) {
        target -= 1;
      }
      final item = _order.removeAt(oldIndex);
      _order.insert(target, item);
    });
    await _repository.setOrder(_order);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AdaptiveScaffold(
      title: l10n.settingsActivityTypes,
      body: _loading
          ? const Center(child: AdaptiveLoadingIndicator())
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Text(
                    l10n.settingsActivityTypesHelp,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
                Expanded(
                  child: ReorderableListView.builder(
                    itemCount: _order.length,
                    onReorder: _reorder,
                    itemBuilder: (context, index) {
                      final type = _order[index];
                      return ListTile(
                        key: ValueKey(type.id),
                        leading: type.adaptiveIcon,
                        title: Text(type.localizedLabel(l10n)),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Switch.adaptive(
                              value: _enabled.contains(type.id),
                              onChanged: (value) => _toggle(type, value),
                            ),
                            const Icon(Icons.drag_handle),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
}
