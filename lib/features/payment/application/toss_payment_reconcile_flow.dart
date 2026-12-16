import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/l10n/payment_localizations.dart';
import '../../../shared/providers/cart_scope.dart';
import '../../../shared/providers/catalog_scope.dart';
import '../../../shared/providers/profile_scope.dart';
import '../data/toss_payment_confirmation_service.dart';
import '../domain/models/payment_models.dart';
import '../presentation/pages/payment_failure_screen.dart';
import '../presentation/pages/payment_success_screen.dart';
import '../presentation/widgets/payment_loading_overlay.dart';
import 'toss_web_draft_checkout_release.dart';

/// Сначала reconcile в Toss; release только при `notPaid == true`.
class TossPaymentReconcileFlow {
  TossPaymentReconcileFlow._();

  static Future<void> reconcileAfterUncertainExit({
    required BuildContext context,
    required String orderDraftId,
    required TossPaymentConfirmationService confirmationService,
    required Future<void> Function() releaseLineReservations,
    String? failureMessage,
    String? failCode,
    String? failMessage,
    bool replaceCurrentRoute = true,
  }) async {
    final lang = context.langCode;
    final draftId = orderDraftId.trim();
    if (draftId.isEmpty) {
      await _openFailure(
        context,
        failureMessage ?? paymentTr(PaymentStringKeys.paymentFailed, lang),
        replace: replaceCurrentRoute,
      );
      return;
    }

    PaymentLoadingOverlay.show(
      context,
      message: paymentTr(PaymentStringKeys.reconcilingPayment, lang),
      useRootNavigator: true,
    );

    try {
      final payload = await confirmationService.reconcilePaymentViaEdgeFunction(
        orderId: draftId,
      );

      if (!context.mounted) return;
      if (Navigator.of(context, rootNavigator: true).canPop()) {
        Navigator.of(context, rootNavigator: true).pop();
      }

      if (confirmationService.isSuccessful(payload)) {
        CartScope.of(context).clearCart();
        await ProfileScope.of(context).load();
        if (!context.mounted) return;
        final navigator = Navigator.of(context);
        final route = MaterialPageRoute<void>(
          builder: (_) => PaymentSuccessScreen(
            status: OrderPaymentStatus.paid,
            orderId: draftId,
            skipOrderPersistence: true,
          ),
        );
        if (replaceCurrentRoute) {
          navigator.pushReplacement(route);
        } else {
          await navigator.push(route);
        }
        return;
      }

      if (confirmationService.isNotPaid(payload)) {
        await releaseLineReservations();
        if (context.mounted) {
          try {
            final database = CatalogScope.of(context).database;
            await releaseWebTossDraftCheckoutReservations(
              database: database,
              orderDraftId: draftId,
              failCode: failCode,
              failMessage: failMessage,
            );
            await CatalogScope.of(context).load();
          } catch (_) {}
        }
        if (!context.mounted) return;
        await _openFailure(
          context,
          failureMessage ??
              paymentTr(PaymentStringKeys.paymentCancelled, lang),
          orderDraftId: draftId,
          confirmationService: confirmationService,
          releaseLineReservations: releaseLineReservations,
          replace: replaceCurrentRoute,
        );
        return;
      }

      final serverError = payload['error']?.toString();
      if (!context.mounted) return;
      await _openFailure(
        context,
        serverError ?? paymentTr(PaymentStringKeys.paymentFailed, lang),
        orderDraftId: draftId,
        confirmationService: confirmationService,
        releaseLineReservations: releaseLineReservations,
        replace: replaceCurrentRoute,
      );
    } on TimeoutException catch (error) {
      if (context.mounted &&
          Navigator.of(context, rootNavigator: true).canPop()) {
        Navigator.of(context, rootNavigator: true).pop();
      }
      if (!context.mounted) return;
      await _openFailure(
        context,
        error.message ?? paymentTr(PaymentStringKeys.tossConfirmTimeout, lang),
        orderDraftId: draftId,
        confirmationService: confirmationService,
        releaseLineReservations: releaseLineReservations,
        replace: replaceCurrentRoute,
      );
    } catch (error) {
      if (context.mounted &&
          Navigator.of(context, rootNavigator: true).canPop()) {
        Navigator.of(context, rootNavigator: true).pop();
      }
      if (!context.mounted) return;
      await _openFailure(
        context,
        paymentTr(PaymentStringKeys.paymentFailed, lang),
        orderDraftId: draftId,
        confirmationService: confirmationService,
        releaseLineReservations: releaseLineReservations,
        replace: replaceCurrentRoute,
      );
    }
  }

  static Future<void> recheckFromFailureScreen({
    required BuildContext context,
    required String orderDraftId,
    required TossPaymentConfirmationService confirmationService,
    required Future<void> Function() releaseLineReservations,
  }) async {
    await reconcileAfterUncertainExit(
      context: context,
      orderDraftId: orderDraftId,
      confirmationService: confirmationService,
      releaseLineReservations: releaseLineReservations,
      failureMessage: paymentTr(PaymentStringKeys.paymentFailed, context.langCode),
      replaceCurrentRoute: false,
    );
  }

  static Future<void> _openFailure(
    BuildContext context,
    String message, {
    String? orderDraftId,
    TossPaymentConfirmationService? confirmationService,
    Future<void> Function()? releaseLineReservations,
    required bool replace,
  }) {
    final screen = PaymentFailureScreen(
      message: message,
      orderDraftId: orderDraftId,
      onRecheckPayment: orderDraftId != null &&
              confirmationService != null &&
              releaseLineReservations != null
          ? () => recheckFromFailureScreen(
                context: context,
                orderDraftId: orderDraftId,
                confirmationService: confirmationService,
                releaseLineReservations: releaseLineReservations,
              )
          : null,
    );
    final route = MaterialPageRoute<void>(builder: (_) => screen);
    if (replace) {
      return Navigator.of(context).pushReplacement(route);
    }
    return Navigator.of(context).push(route);
  }
}