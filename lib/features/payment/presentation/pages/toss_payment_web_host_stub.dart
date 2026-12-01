import 'package:flutter/material.dart';

// noop types — параметры совпадают с [TossWebViewPage].

/// Заглушка для VM/mobile — реальная реализация только при `dart.library.html`.
Widget buildTossPaymentWebHost({
  required String clientKey,
  required String orderId,
  required int amount,
  required String successUrl,
  required String failUrl,
  required String orderName,
  String customerName = '',
  String customerEmail = '',
}) {
  throw UnsupportedError('Toss web host is only available on Web');
}