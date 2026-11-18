/// Document-start script for the Strivara app WebView.
///
/// Hides the sticky brand header (logo + app name) — the native shell already
/// brands the app — and strips the web bottom-nav `pb-safe` inset so it sits
/// flush above the Flutter tab bar instead of leaving a dead strip.
const String webViewMobileChromeScript = r'''
(function () {
  if (window.__strivaraMobileChrome) return;
  window.__strivaraMobileChrome = true;
  var css =
    'header.sticky.top-0{display:none!important}' +
    'nav.sticky.bottom-0{padding-bottom:0!important}';
  var style = document.createElement('style');
  style.id = 'strivara-mobile-chrome';
  style.textContent = css;
  (document.documentElement || document).appendChild(style);
})();
''';
