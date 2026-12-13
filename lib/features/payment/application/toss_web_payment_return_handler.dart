import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/l10n/payment_localizations.dart';
import '../../../shared/providers/cart_scope.dart';
import '../../../shared/providers/catalog_scope.dart';
import '../../../shared/providers/profile_scope.dart';
import 'toss_web_draft_checkout_release.dart';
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

    if (!context.mounted) return;

    final lang = context.langCode;

    if (!snapshot.isSuccess) {
      await _releaseDraftIfPresent(context, snapshot.orderId);
      _markHandledAndStripUrl();
      final message = snapshot.failMessage?.trim();
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => PaymentFailureScreen(
            message: message != null && message.isNotEmpty
                ? message
                : paymentTr(PaymentStringKeys.tossCancelledOrDeclined, lang),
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
      await _releaseDraftIfPresent(context, orderId.isNotEmpty ? orderId : null);
      if (!context.mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => PaymentFailureScreen(
            message: paymentTr(PaymentStringKeys.tossIncompleteReturn, lang),
          ),
        ),
      );
      _markHandledAndStripUrl();
      return;
    }

    PaymentLoadingOverlay.show(
      context,
      message: paymentTr(PaymentStringKeys.tossConfirming, lang),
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
        await _releaseDraftIfPresent(context, orderId);
        if (!context.mounted) return;
        await Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            builder: (_) => PaymentFailureScreen(
              message:
                  serverError ??
                  paymentTr(PaymentStringKeys.tossConfirmFailed, lang),
            ),
          ),
        );
        _markHandledAndStripUrl();
        return;
      }

      _markHandledAndStripUrl();

      final cart = CartScope.of(context);
      cart.clearCart();

      if (!context.mounted) return;
      await ProfileScope.of(context).load();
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
      await _releaseDraftIfPresent(context, orderId);
      if (context.mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        await Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            builder: (_) => PaymentFailureScreen(
              message: paymentTr(PaymentStringKeys.tossConfirmTimeout, lang),
            ),
          ),
        );
      }
      _markHandledAndStripUrl();
    } catch (error, stackTrace) {
      debugPrint('[TossWebReturn] confirm failed: $error');
      debugPrint('$stackTrace');
      await _releaseDraftIfPresent(context, orderId);
      if (context.mounted) {
        if (Navigator.of(context, rootNavigator: true).canPop()) {
          Navigator.of(context, rootNavigator: true).pop();
        }
        await Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            builder: (_) => PaymentFailureScreen(
              message: paymentTrFormat(
                PaymentStringKeys.tossConfirmError,
                lang,
                {'error': error},
              ),
            ),
          ),
        );
      }
      _markHandledAndStripUrl();
    }
  }

  static void _markHandledAndStripUrl() {
    _handledThisSession = true;
    stripTossQueryFromBrowserUrl();
  }

  static Future<void> _releaseDraftIfPresent(
    BuildContext context,
    String? orderDraftId,
  ) async {
    final draftId = orderDraftId?.trim();
    if (draftId == null || draftId.isEmpty) return;
    try {
      final database = CatalogScope.of(context).database;
      await releaseWebTossDraftCheckoutReservations(
        database: database,
        orderDraftId: draftId,
      );
      if (context.mounted) {
        await CatalogScope.of(context).load();
      }
    } catch (error, stackTrace) {
      debugPrint('[TossWebReturn] _releaseDraftIfPresent: $error');
      debugPrint('$stackTrace');
    }
  }
}