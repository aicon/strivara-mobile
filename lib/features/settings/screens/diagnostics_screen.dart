import 'package:strivara/features/sensors/diagnostics/ble_diagnostic_screen.dart';
import 'package:material_ui/material_ui.dart';

/// Settings → Diagnostics.
///
/// The previous local crash-report viewer lived here. This screen is the
/// Bluetooth probe: any nearby device, with a log that can be copied.
class DiagnosticsScreen extends StatelessWidget {
  const DiagnosticsScreen({super.key});

  @override
  Widget build(BuildContext context) => const BleDiagnosticScreen();
}
