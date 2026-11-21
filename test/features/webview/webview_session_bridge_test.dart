import 'package:flutter_test/flutter_test.dart';
import 'package:strivara/features/webview/webview_session_bridge.dart';

void main() {
  test('strivaraNativeBridgeUserScript exposes StrivaraNative actions', () {
    final script = strivaraNativeBridgeUserScript;
    expect(script, contains('window.StrivaraNative'));
    expect(script, contains('requestWebViewTicket'));
    expect(script, contains('openNativeLogin'));
    expect(script, contains('requestNativeLogout'));
    expect(script, contains("callHandler('StrivaraAuth'"));
  });
}
