import 'package:strivara/features/settings/screens/diagnostics_screen.dart';
import 'package:strivara/l10n/app_localizations_en.dart';
import 'package:strivara/shared/adaptive/adaptive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final l10n = AppLocalizationsEn();

  testWidgets('DiagnosticsScreen is the Bluetooth probe', (tester) async {
    await tester.pumpWidget(
      const AdaptiveApp(title: 'Test', home: DiagnosticsScreen()),
    );
    await tester.pump();

    expect(find.text(l10n.diagnosticsTitle), findsOneWidget);
    expect(find.text('2. Scan all'), findsOneWidget);
    expect(find.text(l10n.diagnosticsEnable), findsNothing);
    expect(find.text(l10n.diagnosticsEmpty), findsNothing);
  });
}
