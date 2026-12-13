import 'toss_payment_web_view_types.dart';

/// Разбор redirect Toss (successUrl / failUrl) для WebView и Web DOM.
class TossPaymentRedirect {
  TossPaymentRedirect._();

  static bool isHttpOrHttpsUrl(String url) {
    final lower = url.toLowerCase();
    return lower.startsWith('http://') || lower.startsWith('https://');
  }

  static bool matchesRedirect(String url, String configuredRedirect) {
    if (configuredRedirect.isEmpty) return false;
    if (url.startsWith(configuredRedirect)) return true;

    final parsed = Uri.tryParse(url);
    final expected = Uri.tryParse(configuredRedirect);
    if (parsed == null || expected == null) return false;

    return parsed.scheme == expected.scheme &&
        parsed.host == expected.host &&
        (parsed.path == expected.path ||
            parsed.path.startsWith('${expected.path}/'));
  }

  static String? _decodedQueryParam(Uri? uri, String key) {
    final raw = uri?.queryParameters[key];
    if (raw == null) return null;
    return Uri.decodeComponent(raw).trim();
  }

  static TossPaymentWebViewPopResult _failedPop(
    Uri? uri, {
    String? fallbackCode,
    String? fallbackMessage,
  }) {
    final code = _decodedQueryParam(uri, 'code') ?? fallbackCode;
    final message = _decodedQueryParam(uri, 'message') ?? fallbackMessage;
    return TossPaymentWebViewPopResult(
      result: TossPaymentWebViewResult.failed,
      errorCode: code != null && code.isEmpty ? null : code,
      errorMessage: message != null && message.isEmpty ? null : message,
    );
  }

  /// `null` — redirect не относится к success/fail или payload ещё неполный.
  static TossPaymentWebViewPopResult? resultFromRedirectUrl({
    required String url,
    required String successUrl,
    required String failUrl,
  }) {
    final onSuccessRoute = matchesRedirect(url, successUrl);
    final onFailRoute = matchesRedirect(url, failUrl);
    if (!onSuccessRoute && !onFailRoute) {
      return null;
    }

    final uri = Uri.tryParse(url);
    final paymentKey = _decodedQueryParam(uri, 'paymentKey');
    final hasPaymentKey = paymentKey != null && paymentKey.isNotEmpty;
    final failCode = _decodedQueryParam(uri, 'code');

    if (onSuccessRoute && hasPaymentKey) {
      final orderId = _decodedQueryParam(uri, 'orderId');
      final amountRaw = _decodedQueryParam(uri, 'amount');
      final parsedAmount = amountRaw != null ? int.tryParse(amountRaw) : null;
      return TossPaymentWebViewPopResult(
        result: TossPaymentWebViewResult.success,
        paymentKey: paymentKey,
        orderId: orderId,
        amount: parsedAmount,
      );
    }

    if (!hasPaymentKey &&
        (onFailRoute ||
            (failCode != null &&
                failCode.isNotEmpty &&
                (onSuccessRoute || onFailRoute)))) {
      return _failedPop(uri);
    }

    return null;
  }
}