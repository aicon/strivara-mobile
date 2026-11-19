import 'dart:async';

import 'package:strivara/l10n/app_localizations.dart';
import 'package:strivara/core/constants/ui_constants.dart';
import 'package:strivara/core/services/app_scope.dart';
import 'package:strivara/features/sensors/diagnostics/ble_diagnostic_session.dart';
import 'package:strivara/features/sensors/models/sensor_connection_status.dart';
import 'package:strivara/shared/adaptive/adaptive.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:universal_ble/universal_ble.dart';

/// Isolated universal_ble probe UI. Does not use SensorService / adapters.
///
/// Entry: Settings → Diagnostics.
class BleDiagnosticScreen extends StatefulWidget {
  const BleDiagnosticScreen({super.key});

  @override
  State<BleDiagnosticScreen> createState() => _BleDiagnosticScreenState();
}

class _BleDiagnosticScreenState extends State<BleDiagnosticScreen> {
  late final BleDiagnosticSession _session;
  final _logScroll = ScrollController();
  final List<BleDiagnosticLogEntry> _logs = <BleDiagnosticLogEntry>[];
  List<BleDevice> _devices = const [];
  final Map<String, String> _readings = <String, String>{};
  DateTime? _connectedSince;
  Timer? _stabilityTicker;
  Duration _connectedFor = Duration.zero;
  String? _statusMessage;
  bool _filterHr = false;
  bool _busy = false;
  StreamSubscription<BleDiagnosticLogEntry>? _logSub;
  StreamSubscription<List<BleDevice>>? _devicesSub;
  StreamSubscription<BleDiagnosticReading>? _readingsSub;

  @override
  void initState() {
    super.initState();
    _session = BleDiagnosticSession();
    _logSub = _session.logStream.listen((entry) {
      setState(() => _logs.add(entry));
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_logScroll.hasClients) {
          _logScroll.jumpTo(_logScroll.position.maxScrollExtent);
        }
      });
    });
    _devicesSub = _session.devicesStream.listen((devices) {
      setState(() => _devices = devices);
    });
    _readingsSub = _session.readingsStream.listen((reading) {
      setState(() => _readings[reading.label] = reading.value);
    });
    unawaited(_quiesceProductionSensors());
  }

  /// Stops app-lifetime SensorService scans/links so they cannot race this probe.
  Future<void> _quiesceProductionSensors() async {
    try {
      final services = AppScope.maybeServicesOf(context, listen: false);
      if (services == null) return;
      for (final sensor in services.sensorServices.values) {
        await sensor.stopScan();
        final status = sensor.status;
        if (sensor.connectedDevice != null ||
            status == SensorConnectionStatus.connecting ||
            status == SensorConnectionStatus.reconnecting ||
            status == SensorConnectionStatus.connected) {
          await sensor.disconnect();
        }
      }
      if (!mounted) {
        return;
      }
      setState(() {
        _statusMessage =
            'Production sensor services stopped for isolated probe.';
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _statusMessage = 'Could not quiesce production sensors: $error';
      });
    }
  }

  @override
  void dispose() {
    _stabilityTicker?.cancel();
    _logSub?.cancel();
    _devicesSub?.cancel();
    _readingsSub?.cancel();
    _logScroll.dispose();
    unawaited(_session.dispose());
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) {
      return;
    }
    setState(() {
      _busy = true;
      _statusMessage = null;
    });
    try {
      await action();
    } catch (error) {
      setState(() {
        _statusMessage = 'FAILED: $error';
      });
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  void _startStabilityClock() {
    _stabilityTicker?.cancel();
    _connectedSince = DateTime.now();
    _connectedFor = Duration.zero;
    _stabilityTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      final since = _connectedSince;
      if (since == null || !mounted) {
        return;
      }
      setState(() => _connectedFor = DateTime.now().difference(since));
    });
  }

  void _stopStabilityClock() {
    _stabilityTicker?.cancel();
    _stabilityTicker = null;
    _connectedSince = null;
    _connectedFor = Duration.zero;
  }

  Future<void> _copyLogs() async {
    final text = _logs.map((e) => e.line).join('\n');
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Diagnostic log copied to clipboard')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    final hungarian = Localizations.localeOf(context).languageCode == 'hu';
    final connectedId = _session.connectedDeviceId;
    final stableOk = _connectedFor >= const Duration(minutes: 5);

    return AdaptiveScaffold(
      title: l10n.diagnosticsTitle,
      body: ListView(
        padding: const EdgeInsets.all(UIConstants.paddingStandard),
        children: [
          Text(
            hungarian
                ? 'Bármely Bluetooth-eszköz vizsgálata. A napló felsorolja a szolgáltatásokat és a jellemzőket, és kiolvassa a pulzust, a teljesítményt, a pedálütemet és az akkumulátort, ha az eszköz közli.'
                : 'Inspect any Bluetooth device. The log lists services and characteristics, and reads heart rate, power, cadence, and battery when the device provides them.',
            style: theme.textTheme.bodyMedium,
          ),
          if (_statusMessage != null) ...[
            const SizedBox(height: UIConstants.paddingSmall),
            Text(
              _statusMessage!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ],
          const SizedBox(height: UIConstants.paddingStandard),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              AdaptiveButton(
                label: '1. Permissions',
                onPressed: _busy
                    ? null
                    : () => _run(_session.checkPermissions),
              ),
              AdaptiveButton(
                label: _filterHr ? '2. Scan fitness' : '2. Scan all',
                onPressed: _busy
                    ? null
                    : () => _run(
                        () => _session.startScan(
                          filterHeartRateService: _filterHr,
                        ),
                      ),
              ),
              AdaptiveButton(
                label: _filterHr ? 'Fitness only' : 'All devices',
                variant: AdaptiveButtonVariant.secondary,
                onPressed: _busy
                    ? null
                    : () => setState(() => _filterHr = !_filterHr),
              ),
              AdaptiveButton(
                label: '3. Stop scan',
                variant: AdaptiveButtonVariant.secondary,
                onPressed: _busy ? null : () => _run(_session.stopScan),
              ),
              AdaptiveButton(
                label: 'Disconnect',
                variant: AdaptiveButtonVariant.secondary,
                onPressed: _busy || connectedId == null
                    ? null
                    : () => _run(() async {
                        await _session.disconnect();
                        _stopStabilityClock();
                        setState(_readings.clear);
                      }),
              ),
              AdaptiveButton(
                label: 'Copy log',
                variant: AdaptiveButtonVariant.secondary,
                onPressed: _logs.isEmpty ? null : _copyLogs,
              ),
            ],
          ),
          const SizedBox(height: UIConstants.paddingStandard),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(UIConstants.paddingStandard),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    hungarian ? 'Élő értékek' : 'Live values',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  if (_readings.isEmpty)
                    Text(
                      hungarian ? 'Még nincs mérés.' : 'No measurement yet.',
                      style: theme.textTheme.headlineSmall,
                    )
                  else
                    ..._readings.entries.map(
                      (entry) => Text(
                        '${entry.key}: ${entry.value}',
                        style: theme.textTheme.headlineSmall,
                      ),
                    ),
                  Text(
                    connectedId == null
                        ? 'Not connected'
                        : 'Connected ${_connectedFor.inMinutes}:'
                              '${(_connectedFor.inSeconds % 60).toString().padLeft(2, '0')}'
                              '${stableOk ? '  (≥5 min OK)' : ''}',
                    style: theme.textTheme.bodySmall,
                  ),
                  if (_busy)
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: LinearProgressIndicator(),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: UIConstants.paddingStandard),
          Text(
            hungarian
                ? 'Eszközök (${_devices.length}) — koppints a vizsgálathoz'
                : 'Devices (${_devices.length}) — tap to inspect',
            style: theme.textTheme.titleSmall,
          ),
          const SizedBox(height: UIConstants.paddingSmall),
          if (_devices.isEmpty)
            const Text('No devices yet. Start a scan.')
          else
            ..._devices.map((device) {
              final name = (device.name == null || device.name!.trim().isEmpty)
                  ? '(no name)'
                  : device.name!;
              final isThis = connectedId == device.deviceId;
              return ListTile(
                dense: true,
                title: Text(name),
                subtitle: Text(
                  'id=${device.deviceId}\nrssi=${device.rssi ?? "?"} '
                  'services=${device.services.length}',
                ),
                isThreeLine: true,
                trailing: isThis
                    ? const Icon(Icons.check_circle, color: Colors.green)
                    : (_busy
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.link)),
                onTap: _busy
                    ? null
                    : () => _run(() async {
                        setState(_readings.clear);
                        await _session.connectAndInspect(device);
                        _startStabilityClock();
                        setState(() {});
                      }),
              );
            }),
          const SizedBox(height: UIConstants.paddingStandard),
          Row(
            children: [
              Text('Log', style: theme.textTheme.titleSmall),
              const Spacer(),
              Text('${_logs.length} lines', style: theme.textTheme.bodySmall),
            ],
          ),
          const SizedBox(height: UIConstants.paddingSmall),
          Container(
            height: 280,
            decoration: BoxDecoration(
              border: Border.all(color: theme.dividerColor),
              borderRadius: BorderRadius.circular(8),
              color: theme.colorScheme.surfaceContainerLowest,
            ),
            child: ListView.builder(
              controller: _logScroll,
              padding: const EdgeInsets.all(8),
              itemCount: _logs.length,
              itemBuilder: (context, index) {
                final entry = _logs[index];
                final color = switch (entry.ok) {
                  true => Colors.green.shade800,
                  false => theme.colorScheme.error,
                  null => theme.colorScheme.onSurface,
                };
                return Text(
                  entry.line,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontFamily: 'monospace',
                    color: color,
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
