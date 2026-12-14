// Web PWA: Toss widgets в реальном DOM (webview_flutter не поддерживает loadHtmlString).

import 'dart:async';
import 'dart:convert';
import 'dart:html' as html;
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';

import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/l10n/payment_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import 'toss_payment_web_view_types.dart';
import 'toss_payment_widget_html.dart';
import '../widgets/toss_payment_cheat_sheet.dart';

int _tossViewId = 0;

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
  return TossPaymentWebHost(
    clientKey: clientKey,
    orderId: orderId,
    amount: amount,
    successUrl: successUrl,
    failUrl: failUrl,
    orderName: orderName,
    customerName: customerName,
    customerEmail: customerEmail,
  );
}

class TossPaymentWebHost extends StatefulWidget {
  const TossPaymentWebHost({
    super.key,
    required this.clientKey,
    required this.orderId,
    required this.amount,
    required this.successUrl,
    required this.failUrl,
    required this.orderName,
    this.customerName = '',
    this.customerEmail = '',
  });

  final String clientKey;
  final String orderId;
  final int amount;
  final String successUrl;
  final String failUrl;
  final String orderName;
  final String customerName;
  final String customerEmail;

  @override
  State<TossPaymentWebHost> createState() => _TossPaymentWebHostState();
}

class _TossPaymentWebHostState extends State<TossPaymentWebHost> {
  late final String _viewType;
  late final String _paymentMethodId;
  late final String _agreementId;
  StreamSubscription<html.Event>? _messageSub;
  var _tossWidgetsReady = false;
  var _isCompleting = false;
  var _mountFailed = false;
  String? _requestError;

  @override
  void initState() {
    super.initState();
    final slot = _tossViewId++;
    _viewType = 'toss-payment-host-$slot';
    _paymentMethodId = 'payment-method-$slot';
    _agreementId = 'agreement-$slot';
    _registerTossDomHost();
    _messageSub = html.window.onMessage.listen(_onWindowMessage);
  }

  @override
  void dispose() {
    _messageSub?.cancel();
    super.dispose();
  }

  void _registerTossDomHost() {
    final paymentSelector = '#$_paymentMethodId';
    final agreementSelector = '#$_agreementId';

    // ignore: undefined_prefixed_name
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int viewId) {
      final root = html.DivElement()
        ..style.width = '100%'
        ..style.height = '100%'
        ..style.overflow = 'auto'
        ..style.backgroundColor = '#ffffff';

      root
        ..append(
          html.DivElement()
            ..id = _paymentMethodId
            ..style.width = '100%'
            ..style.minHeight = '48px',
        )
        ..append(
          html.DivElement()
            ..id = _agreementId
            ..style.width = '100%'
            ..style.minHeight = '48px',
        );

      try {
        final script = html.ScriptElement()
          ..type = 'text/javascript'
          ..text = TossPaymentWidgetHtml.buildEmbeddedScript(
            clientKey: widget.clientKey,
            customerKey: widget.orderId,
            orderId: widget.orderId,
            amount: widget.amount,
            successUrl: widget.successUrl,
            failUrl: widget.failUrl,
            orderName: widget.orderName,
            customerName: widget.customerName,
            customerEmail: widget.customerEmail,
            paymentMethodSelector: paymentSelector,
            agreementSelector: agreementSelector,
          );
        root.append(script);
      } catch (error, stackTrace) {
        debugPrint('[TossWebHost] DOM mount error: $error\n$stackTrace');
        root.text = paymentTr(
          PaymentStringKeys.tossInitFailedWeb,
          context.langCode,
        );
        Future.microtask(() {
          if (mounted) setState(() => _mountFailed = true);
        });
      }

      return root;
    });
  }

  void _onWindowMessage(html.MessageEvent event) {
    if (_isCompleting || !mounted) return;

    final data = _messagePayload(event.data);
    if (data == null) return;
    final source = data['source']?.toString();
    if (source != 'dr-jewelry-toss') return;

    final type = data['type']?.toString();
    if (type == 'ready') {
      setState(() {
        _tossWidgetsReady = true;
        _requestError = null;
      });
      return;
    }
    if (type == 'error') {
      debugPrint('[TossWebHost] widget error: ${data['message']}');
      if (!_tossWidgetsReady) {
        setState(() => _mountFailed = true);
      }
      return;
    }
    if (type == 'request-error') {
      final msg = data['message']?.toString() ??
          paymentTr(PaymentStringKeys.tossStartFailed, context.langCode);
      setState(() => _requestError = msg);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(msg),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Map<String, dynamic>? _messagePayload(Object? data) {
    if (data == null) return null;
    if (data is String) {
      try {
        final decoded = jsonDecode(data);
        if (decoded is Map<String, dynamic>) return decoded;
        if (decoded is Map) return Map<String, dynamic>.from(decoded);
      } catch (_) {}
    }
    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }
    return null;
  }

  void _complete(TossPaymentWebViewPopResult result) {
    if (_isCompleting || !mounted) return;
    _isCompleting = true;
    Navigator.of(context).pop(result);
  }

  void _onUserClose() {
    _complete(
      const TossPaymentWebViewPopResult(
        result: TossPaymentWebViewResult.cancelled,
      ),
    );
  }

  Future<void> _submitPayment() async {
    if (!_tossWidgetsReady) return;
    setState(() => _requestError = null);

    html.window.postMessage(
      jsonEncode(const {
        'source': 'dr-jewelry-toss-flutter',
        'type': 'request-payment',
      }),
      '*',
    );
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.langCode;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onUserClose();
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: Text(
            'Toss Payments',
            style: AppTypography.heading(fontSize: 20),
          ),
          leading: IconButton(
            icon: const Icon(Icons.close),
            onPressed: _onUserClose,
          ),
        ),
        body: Column(
          children: [
            const TossPaymentCheatSheetTopBar(),
            if (_requestError != null)
              Material(
                color: AppColors.saleRed.withValues(alpha: 0.12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.error_outline,
                        color: AppColors.saleRed,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _requestError!,
                          style: AppTypography.productMeta().copyWith(
                            color: AppColors.saleRed,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            Expanded(
              child: Stack(
                children: [
                  HtmlElementView(viewType: _viewType),
                  if (!_tossWidgetsReady && !_mountFailed)
                    const Center(
                      child: CircularProgressIndicator(color: AppColors.accent),
                    ),
                  if (_mountFailed)
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          paymentTr(PaymentStringKeys.tossWidgetLoadFailed, lang),
                          textAlign: TextAlign.center,
                          style: AppTypography.productMeta(),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TossPaymentPayArrowHint(visible: _tossWidgetsReady),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        onPressed:
                            _tossWidgetsReady ? _submitPayment : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.accent,
                          foregroundColor: AppColors.textOnAccent,
                          disabledBackgroundColor:
                              AppColors.accent.withValues(alpha: 0.35),
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          _tossWidgetsReady
                              ? paymentTr(
                                  PaymentStringKeys.tossPayButton,
                                  lang,
                                )
                              : paymentTr(
                                  PaymentStringKeys.tossLoadingWidgets,
                                  lang,
                                ),
                          style: AppTypography.caption(
                            fontWeight: FontWeight.w700,
                            color: AppColors.textOnAccent,
                          ).copyWith(fontSize: 15),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}