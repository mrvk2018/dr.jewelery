/// Скрипт и HTML для виджета Daum Postcode (WebView и Web DOM).
class DaumPostcodeEmbed {
  DaumPostcodeEmbed._();

  static const scriptUrl =
      'https://t1.kakaocdn.net/mapjsapi/bundle/postcode/prod/postcode.v2.js';
  static const htmlBaseUrl = 'https://t1.kakaocdn.net/';

  static String escapeJs(String value) {
    return value
        .replaceAll('\\', r'\\')
        .replaceAll('"', r'\"')
        .replaceAll('\n', r'\n')
        .replaceAll('\r', r'\r');
  }

  /// Встроенный JS для Web [HtmlElementView] (контейнер уже в DOM).
  static String buildDomEmbedScript({
    required String containerId,
    String initialQuery = '',
    bool notifyViaPostMessage = true,
  }) {
    final jsQuery = escapeJs(initialQuery.trim());
    final bridgeFn = notifyViaPostMessage
        ? '''
    function daumNotify(payload) {
      try {
        window.postMessage(JSON.stringify({ source: 'dr-jewelry-daum', payload: payload }), '*');
      } catch (e) {}
    }
'''
        : '''
    function daumNotify(payload) {
      if (window.DaumBridge && window.DaumBridge.postMessage) {
        DaumBridge.postMessage(JSON.stringify(payload));
      }
    }
''';

    return '''
    var DAUM_SCRIPT = "$scriptUrl";
    var CONTAINER_ID = "$containerId";
    var INITIAL_QUERY = "$jsQuery";

    $bridgeFn

    function embedPostcode() {
      var wrap = document.getElementById(CONTAINER_ID);
      if (!wrap) {
        daumNotify({ error: "container_missing" });
        return;
      }
      if (typeof daum === "undefined" || !daum.Postcode) {
        daumNotify({ error: "daum_undefined" });
        return;
      }
      var opts = INITIAL_QUERY ? { q: INITIAL_QUERY } : {};
      new daum.Postcode({
        oncomplete: function(data) {
          var roadAddress = data.roadAddress || data.autoRoadAddress || data.address || '';
          daumNotify({
            zonecode: String(data.zonecode || ''),
            roadAddress: roadAddress
          });
        },
        onclose: function(state) {
          if (state === 'FORCE_CLOSE') {
            daumNotify({ cancel: true });
          }
        },
        width: '100%',
        height: '100%'
      }).embed(wrap, opts);
    }

    function loadDaumScript() {
      var existing = document.querySelector('script[data-daum-postcode]');
      if (existing) {
        embedPostcode();
        return;
      }
      var script = document.createElement('script');
      script.src = DAUM_SCRIPT;
      script.async = true;
      script.setAttribute('data-daum-postcode', '1');
      script.onload = function() { embedPostcode(); };
      script.onerror = function() {
        daumNotify({ error: "script_load_failed" });
      };
      document.head.appendChild(script);
    }

    loadDaumScript();
''';
  }

  /// HTML для Android/iOS WebView.
  static String buildMobileWebViewHtml({String initialQuery = ''}) {
    final jsQuery = escapeJs(initialQuery.trim());

    return '''
<!DOCTYPE html>
<html lang="ko">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">
  <title>Daum Postcode</title>
  <style>
    html, body { margin: 0; padding: 0; width: 100%; height: 100%; background: #fff; }
    #wrap { width: 100%; height: 100%; min-height: 420px; }
  </style>
</head>
<body>
  <div id="wrap"></div>
  <script>
    var DAUM_SCRIPT = "$scriptUrl";
    var INITIAL_QUERY = "$jsQuery";

    function sendToFlutter(payload) {
      if (window.DaumBridge && window.DaumBridge.postMessage) {
        DaumBridge.postMessage(JSON.stringify(payload));
      }
    }

    function embedPostcode() {
      if (typeof daum === "undefined" || !daum.Postcode) {
        sendToFlutter({ error: "daum_undefined" });
        return;
      }
      var opts = INITIAL_QUERY ? { q: INITIAL_QUERY } : {};
      new daum.Postcode({
        oncomplete: function(data) {
          var roadAddress = data.roadAddress || data.autoRoadAddress || data.address || '';
          sendToFlutter({
            zonecode: String(data.zonecode || ''),
            roadAddress: roadAddress
          });
        },
        onclose: function(state) {
          if (state === 'FORCE_CLOSE') {
            sendToFlutter({ cancel: true });
          }
        },
        width: '100%',
        height: '100%'
      }).embed(document.getElementById('wrap'), opts);
    }

    function loadDaumScript() {
      var existing = document.querySelector('script[data-daum-postcode]');
      if (existing) {
        embedPostcode();
        return;
      }
      var script = document.createElement('script');
      script.src = DAUM_SCRIPT;
      script.async = true;
      script.setAttribute('data-daum-postcode', '1');
      script.onload = function() { embedPostcode(); };
      script.onerror = function() {
        sendToFlutter({ error: "script_load_failed" });
      };
      document.head.appendChild(script);
    }

    if (document.readyState === 'loading') {
      document.addEventListener('DOMContentLoaded', loadDaumScript);
    } else {
      loadDaumScript();
    }
  </script>
</body>
</html>
''';
  }
}