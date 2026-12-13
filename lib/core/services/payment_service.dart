import 'package:flutter/foundation.dart';

import '../constants/toss_payments_config.dart';
import '../../features/payment/domain/models/payment_models.dart';

/// Параметры открытия Toss Payments Widget v2 во встроенном WebView (HTML + SDK).
class TossPaymentLaunchConfig {
  const TossPaymentLaunchConfig({
    required this.clientKey,
    required this.orderId,
    required this.amount,
    required this.method,
    required this.successUrl,
    required this.failUrl,
    this.orderName = 'Dr.Jewelry order',
    this.customerName = '',
    this.customerEmail = '',
  });

  final String clientKey;
  final String orderId;
  final int amount;
  final PaymentMethodType method;
  final String successUrl;
  final String failUrl;
  final String orderName;
  final String customerName;
  final String customerEmail;
}

/// Публичный client key и redirect URL задаются при инициализации (не хранить secret key).
class PaymentServiceConfig {
  const PaymentServiceConfig({
    this.tossClientKey = '',
    this.createOrderDraftUrl,
    this.successRedirectUrl = '',
    this.failRedirectUrl = '',
  });

  /// Toss Payments client key (test/live) — только публичный ключ.
  final String tossClientKey;

  /// Будущий REST endpoint: POST черновика заказа → `{ "orderId": "..." }`.
  final String? createOrderDraftUrl;

  final String successRedirectUrl;
  final String failRedirectUrl;
}

/// Оплата и подготовка Toss Widget; UI вызывает через [paymentService].
class PaymentService {
  PaymentService._({PaymentServiceConfig config = const PaymentServiceConfig()})
      : _config = config;

  static PaymentService? _instance;

  /// Единая точка доступа для экранов оплаты.
  static PaymentService get instance =>
      _instance ??= PaymentService._();

  /// HTTPS return URLs для PWA (тот же origin, query от Toss после оплаты).
  static PaymentServiceConfig _defaultConfig() {
    final clientKey = TossPaymentsConfig.tossClientKey;
    if (kIsWeb) {
      final base = Uri.base;
      final returnUri = base.replace(
        queryParameters: const {},
        fragment: '',
      );
      var returnUrl = returnUri.toString();
      if (!returnUrl.endsWith('/')) {
        returnUrl = '$returnUrl/';
      }
      return PaymentServiceConfig(
        tossClientKey: clientKey,
        successRedirectUrl: returnUrl,
        failRedirectUrl: returnUrl,
      );
    }
    return PaymentServiceConfig(
      tossClientKey: clientKey,
      successRedirectUrl: TossPaymentsConfig.mobileSuccessRedirectUrl,
      failRedirectUrl: TossPaymentsConfig.mobileFailRedirectUrl,
    );
  }

  /// Активация с публичным client key из [TossPaymentsConfig] (после Supabase.init).
  static void configure() {
    configureWith(_defaultConfig());
  }

  /// Переинициализация (тесты, смена окружения, custom config).
  static void configureWith(PaymentServiceConfig config) {
    _instance = PaymentService._(config: config);
  }

  final PaymentServiceConfig _config;

  TossPaymentLaunchConfig? _lastTossLaunchConfig;

  /// Последняя успешно подготовленная конфигурация WebView (после [initializeTossPayment]).
  TossPaymentLaunchConfig? get lastTossLaunchConfig => _lastTossLaunchConfig;

  String get successRedirectUrl => _config.successRedirectUrl;

  String get failRedirectUrl => _config.failRedirectUrl;

  /// Создаёт черновик заказа на бэкенде и возвращает [orderId] для Toss.
  ///
  /// Сейчас заглушка; при появлении API — POST на [_config.createOrderDraftUrl].
  Future<String> createOrderDraft({
    required int amount,
    required Map<String, dynamic> shippingAddress,
  }) async {
    if (amount <= 0) {
      throw ArgumentError.value(amount, 'amount', 'must be positive');
    }

    final endpoint = _config.createOrderDraftUrl;
    if (endpoint != null && endpoint.isNotEmpty) {
      // TODO(prod): HTTP POST { amount, shippingAddress } → parse orderId.
      // Secret key и подпись платежа — только на сервере.
    }

    final timestamp = DateTime.now().millisecondsSinceEpoch;
    return 'ORD-$timestamp';
  }

  /// Готовит параметры Toss Payments Widget v2 для WebView ([loadHtmlString] + SDK).
  ///
  /// Способ оплаты пользователь выбирает внутри Toss (`renderPaymentMethods`).
  /// [method] — legacy-метка для конфига; по умолчанию универсальный виджет.
  Future<bool> initializeTossPayment({
    required String orderId,
    required int amount,
    PaymentMethodType method = PaymentMethodType.tossPay,
    String orderName = 'Dr.Jewelry order',
    String customerName = '',
    String customerEmail = '',
  }) async {
    _lastTossLaunchConfig = null;

    if (orderId.isEmpty || amount <= 0) {
      return false;
    }

    if (_config.tossClientKey.isEmpty) {
      return false;
    }

    _lastTossLaunchConfig = TossPaymentLaunchConfig(
      clientKey: _config.tossClientKey,
      orderId: orderId,
      amount: amount,
      method: method,
      successUrl: _config.successRedirectUrl,
      failUrl: _config.failRedirectUrl,
      orderName: orderName,
      customerName: customerName,
      customerEmail: customerEmail,
    );

    return true;
  }
}

/// Глобальный accessor для [PaymentScreen] и других UI-слоёв.
PaymentService get paymentService => PaymentService.instance;
