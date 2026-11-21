import 'package:material_ui/material_ui.dart';
import 'package:strivara/core/theme/brand_colors.dart';
import 'package:strivara/features/webview/webview_load_error.dart';
import 'package:strivara/l10n/app_localizations.dart';
import 'package:strivara/shared/adaptive/adaptive.dart';

/// Native Strivara card covering a failed WebView main-frame load.
class WebViewLoadErrorOverlay extends StatelessWidget {
  const WebViewLoadErrorOverlay({
    super.key,
    required this.error,
    required this.onRetry,
    this.retrying = false,
  });

  final WebViewLoadError error;
  final VoidCallback onRetry;
  final bool retrying;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final brand = BrandColors.of(context).brand;

    final scheme = Theme.of(context).colorScheme;
    final surface = scheme.surface;

    if (retrying) {
      return ColoredBox(
        color: surface,
        child: const Center(child: AdaptiveLoadingIndicator()),
      );
    }

    final message = switch (error.kind) {
      WebViewLoadErrorKind.offline => l10n.webViewOfflineMessage,
      WebViewLoadErrorKind.serverUnavailable =>
        l10n.webViewServerUnavailableMessage,
    };
    final icon = switch (error.kind) {
      WebViewLoadErrorKind.offline => Icons.wifi_off_rounded,
      WebViewLoadErrorKind.serverUnavailable => Icons.cloud_off_rounded,
    };

    return ColoredBox(
      color: surface,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 48, color: brand),
                const SizedBox(height: 16),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: scheme.onSurface,
                      ),
                ),
                const SizedBox(height: 24),
                AdaptiveButton(
                  label: l10n.webViewRetry,
                  onPressed: onRetry,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
