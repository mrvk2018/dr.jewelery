import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../shared/providers/cart_scope.dart';
import '../../../shared/providers/catalog_scope.dart';
import '../../../shared/providers/profile_scope.dart';
import '../data/toss_payment_confirmation_service.dart';
import '../domain/models/payment_models.dart';
import '../presentation/pages/payment_failure_screen.dart';
import '../presentation/pages/payment_success_screen.dart';
import '../presentation/widgets/payment_loading_overlay.dart';
import 'toss_web_return.dart';

/// Один раз за загрузку PWA: confirm после redirect Toss на successUrl.
class TossWebPaymentReturnHandler {
  TossWebPaymentReturnHandler._();

  static var _handledThisSession = false;
  static final _confirmationService = TossPaymentConfirmationService();

  static Future<void> tryCompleteFromUrl(BuildContext context) async {
    if (!kIsWeb || _handledThisSession) return;

    final snapshot = readTossRedirectFromBrowser();
    if (snapshot == null) return;

    _handledThisSession = true;
    stripTossQueryFromBrowserUrl();

    if (!context.mounted) return;

    if (!snapshot.isSuccess) {
      final message = snapshot.failMessage?.trim();
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => PaymentFailureScreen(
            message: message != null && message.isNotEmpty
                ? message
                : 'Оплата отменена или отклонена банком.',
          ),
        ),
      );
      return;
    }

    final paymentKey = snapshot.paymentKey?.trim() ?? '';
    final orderId = snapshot.orderId?.trim() ?? '';
    final amount = snapshot.amount ?? 0;
    if (paymentKey.isEmpty || orderId.isEmpty || amount <= 0) {
      debugPrint(
        '[TossWebReturn] incomplete query paymentKey=$paymentKey orderId=$orderId amount=$amount',
      );
      return;
    }

    PaymentLoadingOverlay.show(
      context,
      message: 'Подтверждение оплаты…',
      useRootNavigator: true,
    );

    try {
      final confirmPayload =
          await _confirmationService.confirmPaymentViaEdgeFunction(
        paymentKey: paymentKey,
        orderId: orderId,
        amount: amount,
      ).timeout(const Duration(seconds: 25));

      if (!context.mounted) return;
      Navigator.of(context, rootNavigator: true).pop();

      if (!_confirmationService.isSuccessful(confirmPayload)) {
        final serverError = confirmPayload['error']?.toString();
        if (!context.mounted) return;
        await Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            builder: (_) => PaymentFailureScreen(
              message: serverError ?? 'Не удалось подтвердить оплату.',
            ),
          ),
        );
        return;
      }

      final database = CatalogScope.of(context).database;
      final cart = CartScope.of(context);
      for (final item in cart.items) {
        final productId = item.loadedProduct.id;
        if (productId.trim().isEmpty) continue;
        await database.confirmProductPaid(productId);
      }

      if (!context.mounted) return;
      await ProfileScope.of(context).load();
      if (!context.mounted) return;

      cart.clearCart();

      if (!context.mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => PaymentSuccessScreen(
            status: OrderPaymentStatus.paid,
            orderId: orderId,
            skipOrderPersistence: true,
          ),
        ),
      );
    } on TimeoutException {
      if (context.mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        await Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            builder: (_) => const PaymentFailureScreen(
              message: 'Таймаут подтверждения оплаты. Проверьте заказы в профиле.',
            ),
          ),
        );
      }
    } catch (error, stackTrace) {
      debugPrint('[TossWebReturn] confirm failed: $error');
      debugPrint('$stackTrace');
      if (context.mounted) {
        if (Navigator.of(context, rootNavigator: true).canPop()) {
          Navigator.of(context, rootNavigator: true).pop();
        }
        await Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            builder: (_) => PaymentFailureScreen(
              message: 'Ошибка подтверждения: $error',
            ),
          ),
        );
      }
    }
  }
}