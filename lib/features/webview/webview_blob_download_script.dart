/// Injected on each page finish so Strivara blob/`<a download>` clicks reach
/// the Flutter JS handler (`StrivaraDownload`) instead of being ignored by
/// the native WebView download listener.
///
/// Port of FitBridge `DOWNLOAD_CAPTURE_SCRIPT` for `flutter_inappwebview`
/// `callHandler` instead of an Android `@JavascriptInterface`.
const String webViewBlobDownloadScript = r'''
(function(){
  if (window.__strivaraDownload) return;
  window.__strivaraDownload = true;
  var held = new Map();
  var origCreate = URL.createObjectURL.bind(URL);
  var origRevoke = URL.revokeObjectURL.bind(URL);
  URL.createObjectURL = function(obj) {
    var url = origCreate(obj);
    if (obj instanceof Blob) held.set(url, obj);
    return url;
  };
  URL.revokeObjectURL = function(url) {
    setTimeout(function(){ held.delete(url); origRevoke(url); }, 20000);
  };
  document.addEventListener('click', function(event) {
    var node = event.target;
    var anchor = node && node.closest ? node.closest('a[download]') : null;
    if (!anchor) return;
    var href = anchor.href || '';
    if (href.indexOf('blob:') !== 0) return;
    var blob = held.get(href);
    if (!blob) return;
    event.preventDefault();
    event.stopImmediatePropagation();
    var name = anchor.getAttribute('download') || 'strivara-download';
    var mime = blob.type || 'application/octet-stream';
    var id = String(Date.now()) + '-' + Math.random().toString(16).slice(2);
    var reader = new FileReader();
    reader.onloadend = function() {
      if (!window.flutter_inappwebview || !window.flutter_inappwebview.callHandler) return;
      var result = String(reader.result || '');
      var comma = result.indexOf(',');
      var data = comma >= 0 ? result.substring(comma + 1) : '';
      window.flutter_inappwebview.callHandler('StrivaraDownload', {
        action: 'start',
        id: id,
        name: name,
        mime: mime
      });
      var size = 262144;
      for (var i = 0; i < data.length; i += size) {
        window.flutter_inappwebview.callHandler('StrivaraDownload', {
          action: 'chunk',
          id: id,
          data: data.substring(i, Math.min(i + size, data.length))
        });
      }
      window.flutter_inappwebview.callHandler('StrivaraDownload', {
        action: 'finish',
        id: id
      });
    };
    reader.onerror = function() {
      if (window.flutter_inappwebview && window.flutter_inappwebview.callHandler) {
        window.flutter_inappwebview.callHandler('StrivaraDownload', {
          action: 'fail',
          id: id
        });
      }
    };
    reader.readAsDataURL(blob);
  }, true);
})();
''';
