import 'dart:html' as html;

import 'toss_web_return_stub.dart';

export 'toss_web_return_stub.dart';

TossWebRedirectSnapshot? readTossRedirectFromBrowser() {
  final uri = Uri.parse(html.window.location.href);
  final paymentKey = uri.queryParameters['paymentKey']?.trim();
  if (paymentKey != null && paymentKey.isNotEmpty) {
    final orderId = uri.queryParameters['orderId']?.trim();
    final amountRaw = uri.queryParameters['amount'];
    final amount = amountRaw != null ? int.tryParse(amountRaw) : null;
    return TossWebRedirectSnapshot.success(
      paymentKey: paymentKey,
      orderId: orderId ?? '',
      amount: amount ?? 0,
    );
  }

  final failCode = uri.queryParameters['code']?.trim();
  final failMessage = uri.queryParameters['message']?.trim();
  if (failCode != null && failCode.isNotEmpty) {
    return TossWebRedirectSnapshot.failure(
      failCode: failCode,
      failMessage: failMessage,
    );
  }

  return null;
}

void stripTossQueryFromBrowserUrl() {
  final href = html.window.location.href;
  final uri = Uri.parse(href);
  if (uri.queryParameters.isEmpty) return;
  final hasToss =
      uri.queryParameters.containsKey('paymentKey') ||
      uri.queryParameters.containsKey('code') ||
      uri.queryParameters.containsKey('orderId');
  if (!hasToss) return;

  final cleaned = uri.replace(queryParameters: const {});
  html.window.history.replaceState(null, '', cleaned.toString());
}