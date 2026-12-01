/// Исход WebView Toss Payments для [PaymentScreen].
enum TossPaymentWebViewResult {
  success,
  failed,
  cancelled,
}

/// Redirect Toss (successUrl) → query `paymentKey`, `orderId`, `amount`.
class TossPaymentWebViewPopResult {
  const TossPaymentWebViewPopResult({
    required this.result,
    this.paymentKey,
    this.orderId,
    this.amount,
  });

  final TossPaymentWebViewResult result;
  final String? paymentKey;
  final String? orderId;
  final int? amount;

  bool get hasConfirmPayload =>
      paymentKey != null &&
      paymentKey!.trim().isNotEmpty &&
      orderId != null &&
      orderId!.trim().isNotEmpty &&
      amount != null &&
      amount! > 0;
}