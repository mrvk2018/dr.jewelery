/// HTML-оболочка виджета Toss Payments v2 (mobile WebView и Web DOM).
class TossPaymentWidgetHtml {
  TossPaymentWidgetHtml._();

  static const tossSdkUrl = 'https://js.tosspayments.com/v2/standard';
  static const documentBaseUrl = 'https://js.tosspayments.com/';

  static String _escapeJsString(String value) {
    return value
        .replaceAll('\\', r'\\')
        .replaceAll('"', r'\"')
        .replaceAll('\n', r'\n')
        .replaceAll('\r', r'\r');
  }

  /// Только встроенный JS (без обёртки документа) — для Web DOM.
  static String buildEmbeddedScript({
    required String clientKey,
    required String customerKey,
    required String orderId,
    required int amount,
    required String successUrl,
    required String failUrl,
    required String orderName,
    String customerName = '',
    String customerEmail = '',
    bool notifyViaPostMessage = true,
    String paymentMethodSelector = '#payment-method',
    String agreementSelector = '#agreement',
  }) {
    return build(
      clientKey: clientKey,
      customerKey: customerKey,
      orderId: orderId,
      amount: amount,
      successUrl: successUrl,
      failUrl: failUrl,
      orderName: orderName,
      customerName: customerName,
      customerEmail: customerEmail,
      notifyViaPostMessage: notifyViaPostMessage,
      includeNativeCardAppScheme: false,
      bodyOnly: true,
      paymentMethodSelector: paymentMethodSelector,
      agreementSelector: agreementSelector,
    );
  }

  static String build({
    required String clientKey,
    required String customerKey,
    required String orderId,
    required int amount,
    required String successUrl,
    required String failUrl,
    required String orderName,
    String customerName = '',
    String customerEmail = '',
    bool notifyViaPostMessage = false,
    bool includeNativeCardAppScheme = false,
    bool bodyOnly = false,
    String paymentMethodSelector = '#payment-method',
    String agreementSelector = '#agreement',
  }) {
    final jsClientKey = _escapeJsString(clientKey);
    final jsCustomerKey = _escapeJsString(customerKey);
    final jsOrderId = _escapeJsString(orderId);
    final jsSuccessUrl = _escapeJsString(successUrl);
    final jsFailUrl = _escapeJsString(failUrl);
    final jsOrderName = _escapeJsString(orderName);
    final jsCustomerName = _escapeJsString(customerName);
    final jsCustomerEmail = _escapeJsString(customerEmail);
    final jsPaymentSelector = _escapeJsString(paymentMethodSelector);
    final jsAgreementSelector = _escapeJsString(agreementSelector);
    final customerFieldsJs = (customerName.isNotEmpty || customerEmail.isNotEmpty)
        ? '''
          customerName: "$jsCustomerName",
          customerEmail: "$jsCustomerEmail",
        '''
        : '';

    final cardAppSchemeJs = includeNativeCardAppScheme
        ? '''
          card: { appScheme: "drjewelry://" },
'''
        : '';

    final readyBridge = notifyViaPostMessage
        ? '''
    function tossPostMessage(payload) {
      try {
        window.postMessage(JSON.stringify(payload), '*');
      } catch (e) {}
    }
    function notifyTossReady() {
      tossPostMessage({ source: 'dr-jewelry-toss', type: 'ready' });
    }
'''
        : '''
    function notifyTossReady() {
      if (typeof TossBridge !== "undefined") {
        TossBridge.postMessage("ready");
      }
    }
''';

    final scriptBody = '''
    var TOSS_SDK_URL = "$tossSdkUrl";
    var tossWidgets = null;

    $readyBridge

    async function initToss() {
      try {
        if (typeof TossPayments === "undefined") {
          throw new Error("TossPayments is undefined after SDK load");
        }
        const tossPayments = TossPayments("$jsClientKey");
        tossWidgets = tossPayments.widgets({ customerKey: "$jsCustomerKey" });

        await tossWidgets.setAmount({
          currency: "KRW",
          value: $amount
        });

        await tossWidgets.renderPaymentMethods({
          selector: "$jsPaymentSelector",
          variantKey: "DEFAULT"
        });

        await tossWidgets.renderAgreement({
          selector: "$jsAgreementSelector",
          variantKey: "AGREEMENT"
        });

        notifyTossReady();
        console.log("Toss widgets ready");
      } catch (error) {
        var msg = (error && error.message) ? error.message : String(error);
        console.error("Toss init error:", msg);
        if (typeof tossPostMessage === 'function') {
          tossPostMessage({ source: 'dr-jewelry-toss', type: 'error', message: msg });
        }
      }
    }

    async function requestTossPayment() {
      try {
        if (!tossWidgets) {
          var notReady = "Toss widgets not ready";
          console.error(notReady);
          if (typeof tossPostMessage === 'function') {
            tossPostMessage({ source: 'dr-jewelry-toss', type: 'request-error', message: notReady });
          }
          return;
        }
        try {
          sessionStorage.setItem('drjewelry-toss-pending', JSON.stringify({
            orderId: "$jsOrderId",
            amount: $amount,
            currency: "KRW"
          }));
        } catch (storageErr) {}
        await tossWidgets.requestPayment({
          orderId: "$jsOrderId",
          orderName: "$jsOrderName",
          successUrl: "$jsSuccessUrl",
          failUrl: "$jsFailUrl",
          $customerFieldsJs
          $cardAppSchemeJs
        });
      } catch (error) {
        var msg = (error && error.message) ? error.message : String(error);
        console.error("requestPayment error:", msg);
        if (typeof tossPostMessage === 'function') {
          tossPostMessage({ source: 'dr-jewelry-toss', type: 'request-error', message: msg });
        }
      }
    }
    window.requestTossPayment = requestTossPayment;
    try { window.top.requestTossPayment = requestTossPayment; } catch (e) {}

    window.addEventListener('message', function(event) {
      try {
        var raw = event.data;
        var data = (typeof raw === 'string') ? JSON.parse(raw) : raw;
        if (!data || data.source !== 'dr-jewelry-toss-flutter') return;
        if (data.type === 'request-payment') {
          requestTossPayment();
        }
      } catch (listenerErr) {
        console.error('Toss message listener:', listenerErr);
      }
    });

    function loadTossSdk() {
      var existing = document.querySelector('script[data-toss-sdk]');
      if (existing) {
        initToss();
        return;
      }
      var script = document.createElement('script');
      script.src = TOSS_SDK_URL;
      script.async = true;
      script.setAttribute('data-toss-sdk', '1');
      script.onload = function() { initToss(); };
      script.onerror = function() {
        console.error("Failed to load Toss SDK");
        if (typeof tossPostMessage === 'function') {
          tossPostMessage({ source: 'dr-jewelry-toss', type: 'error', message: 'sdk_load_failed' });
        }
      };
      document.head.appendChild(script);
    }

    if (document.readyState === 'loading') {
      document.addEventListener('DOMContentLoaded', loadTossSdk);
    } else {
      loadTossSdk();
    }
''';

    if (bodyOnly) {
      return scriptBody;
    }

    return '''
<!DOCTYPE html>
<html lang="ko">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <style>
    html, body { margin: 0; padding: 8px; background: #fff; font-family: system-ui, sans-serif; }
    #payment-method, #agreement { width: 100%; min-height: 48px; }
  </style>
</head>
<body>
  <div id="payment-method"></div>
  <div id="agreement"></div>
  <script>
$scriptBody
  </script>
</body>
</html>
''';
  }
}