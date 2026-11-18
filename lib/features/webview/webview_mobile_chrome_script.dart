/// Document-start script for the Strivara app WebView.
///
/// Hides the sticky brand header (logo + app name) — the native shell already
/// brands the app — and strips the web bottom-nav `pb-safe` inset so it sits
/// flush above the Flutter tab bar instead of leaving a dead strip.
///
/// Activity detail pins the map with Tailwind's `max-lg:top-below-nav` (navbar
/// height). With the web header hidden that offset leaves a dead band and the
/// map floats mid-screen while charts scroll through it. Override the
/// responsive utility class name (not bare `.top-below-nav`) so sticky pins to
/// the top of the WebView.
const String webViewMobileChromeScript = r'''
(function () {
  var css =
    'header.sticky.top-0{display:none!important}' +
    'nav.sticky.bottom-0{padding-bottom:0!important}' +
    /* ActivityGallery uses max-lg:top-below-nav — bare .top-below-nav never matches. */
    '.top-below-nav,.max-lg\\:top-below-nav{top:0!important}';
  function apply() {
    var style = document.getElementById('strivara-mobile-chrome');
    if (!style) {
      style = document.createElement('style');
      style.id = 'strivara-mobile-chrome';
      (document.head || document.documentElement || document).appendChild(style);
    }
    style.textContent = css;
  }
  apply();
  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', apply);
  }
})();
''';
