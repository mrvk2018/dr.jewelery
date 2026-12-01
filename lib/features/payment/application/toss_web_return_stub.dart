/// Снимок redirect Toss в браузере (только Web).
class TossWebRedirectSnapshot {
  const TossWebRedirectSnapshot.success({
    required this.paymentKey,
    required this.orderId,
    required this.amount,
  }) : isSuccess = true,
       failCode = null,
       failMessage = null;

  const TossWebRedirectSnapshot.failure({
    this.failCode,
    this.failMessage,
  })  : isSuccess = false,
        paymentKey = null,
        orderId = null,
        amount = null;

  final bool isSuccess;
  final String? paymentKey;
  final String? orderId;
  final int? amount;
  final String? failCode;
  final String? failMessage;
}

TossWebRedirectSnapshot? readTossRedirectFromBrowser() => null;

void stripTossQueryFromBrowserUrl() {}