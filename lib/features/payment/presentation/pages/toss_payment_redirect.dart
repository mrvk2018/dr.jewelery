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
    final paymentKey = uri?.queryParameters['paymentKey']?.trim();
    final hasPaymentKey = paymentKey != null && paymentKey.isNotEmpty;
    final failCode = uri?.queryParameters['code']?.trim();

    if (onFailRoute && !hasPaymentKey && failCode != null && failCode.isNotEmpty) {
      return const TossPaymentWebViewPopResult(
        result: TossPaymentWebViewResult.failed,
      );
    }

    if (onSuccessRoute && hasPaymentKey) {
      final orderId = uri?.queryParameters['orderId']?.trim();
      final amountRaw = uri?.queryParameters['amount'];
      final parsedAmount = amountRaw != null ? int.tryParse(amountRaw) : null;
      return TossPaymentWebViewPopResult(
        result: TossPaymentWebViewResult.success,
        paymentKey: paymentKey,
        orderId: orderId,
        amount: parsedAmount,
      );
    }

    if (onFailRoute && failUrl != successUrl) {
      return const TossPaymentWebViewPopResult(
        result: TossPaymentWebViewResult.failed,
      );
    }

    return null;
  }
}