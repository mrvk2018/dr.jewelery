import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../payment/presentation/pages/payment_screen.dart';
import '../utils/checkout_unavailable_messages.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/l10n/checkout_localizations.dart';
import '../../../../core/services/checkout_address_storage.dart';
import '../../../../core/services/database_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/korean_phone_formatter.dart';
import '../../../../core/utils/loyalty_cashback.dart';
import '../../../../shared/models/seller_item.dart';
import '../../../../shared/models/seller_referral_apply_result.dart';
import '../../../../shared/providers/cart_controller.dart';
import '../../../../shared/providers/cart_scope.dart';
import '../../../../shared/providers/catalog_scope.dart';
import '../../../../shared/providers/profile_scope.dart';
import '../../domain/checkout_seller_referral_discount.dart';
import '../../domain/models/delivery_method.dart';
import '../../domain/models/shipping_address.dart';
import '../../../../shared/widgets/merchant_legal_widgets.dart';
import 'daum_postcode_picker.dart';

/// Экран оформления заказа с корейской логистикой (PIPA / Daum Postcode).
class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({
    super.key,
    required this.productsTotal,
    this.checkoutItems,
  });

  final int productsTotal;

  /// Позиции этого заказа. Если `null` — на оплате используется вся корзина.
  final List<CartItem>? checkoutItems;

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final TextEditingController _postalCodeController = TextEditingController();
  final TextEditingController _roadAddressController = TextEditingController();
  final TextEditingController _detailAddressController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _sellerPromoController = TextEditingController();

  DeliveryMethod _deliveryMethod = DeliveryMethod.courier;

  bool get _isPickup => _deliveryMethod == DeliveryMethod.pickup;
  bool _isSearchingAddress = false;
  bool _isApplyingSellerPromo = false;
  bool _isValidatingCheckout = false;
  bool _checkoutTermsAccepted = false;
  String? _validationMessage;
  String? _sellerPromoInfoMessage;
  int _referralGoldDiscountPercent = 0;
  int _referralSilverDiscountPercent = 0;
  String _appliedSellerCode = '';
  String _appliedSellerName = '';
  bool _boundSellerPromo = false;

  String tr(String key) => checkoutTr(key, context.langCode);

  static bool _sellerPromoHasDiscount(SellerReferralApplyResult result) =>
      result.goldDiscountPercent > 0 || result.silverDiscountPercent > 0;

  int get _deliveryFee => _deliveryMethod.feeKrw;

  @override
  void initState() {
    super.initState();
    unawaited(_loadCachedCheckoutAddress());
    unawaited(CartController.refreshBonusCheckoutSettings(DatabaseService.create()));
  }

  String get _bonusPercentLabel {
    final p = CartController.bonusCheckoutMaxPercent;
    if (p % 1 == 0) return p.toInt().toString();
    return p.toStringAsFixed(1);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final cart = CartScope.of(context);
    if (cart.hasAppliedSellerPromo) {
      final code = SellerItem.normalizePromoCode(cart.promoCode);
      final percentsChanged =
          _referralGoldDiscountPercent != cart.sellerGoldDiscountPercent ||
          _referralSilverDiscountPercent != cart.sellerSilverDiscountPercent ||
          _appliedSellerCode != code;
      if (_sellerPromoController.text.trim().isEmpty || percentsChanged) {
        _sellerPromoController.text = code;
        _referralGoldDiscountPercent = cart.sellerGoldDiscountPercent;
        _referralSilverDiscountPercent = cart.sellerSilverDiscountPercent;
        _appliedSellerCode = code;
        _appliedSellerName = cart.sellerPromoName;
      }
    }
    final authed = ProfileScope.of(context).isAuthenticated;
    if (authed &&
        cart.hasAppliedSellerPromo &&
        _sellerPromoController.text.trim().isNotEmpty &&
        !_boundSellerPromo) {
      _boundSellerPromo = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(_applySellerPromo());
      });
    }
  }

  Future<void> _loadCachedCheckoutAddress() async {
    final storage = await CheckoutAddressStorage.create();
    if (!mounted) return;
    setState(() {
      _postalCodeController.text = storage.postalCode;
      _roadAddressController.text = storage.roadAddress;
      _detailAddressController.text = storage.detailAddress;
      _nameController.text = storage.recipientName;
      _phoneController.text = storage.phone;
    });
  }

  Future<void> _persistCachedCheckoutAddress() async {
    final storage = await CheckoutAddressStorage.create();
    await storage.save(
      postalCode: _postalCodeController.text.trim(),
      roadAddress: _roadAddressController.text.trim(),
      detailAddress: _detailAddressController.text.trim(),
      recipientName: _nameController.text.trim(),
      phone: _phoneController.text.trim(),
    );
  }

  void _onCheckoutFieldChanged() {
    if (_validationMessage != null) {
      setState(() => _validationMessage = null);
    }
    unawaited(_persistCachedCheckoutAddress());
  }

  @override
  void dispose() {
    _postalCodeController.dispose();
    _roadAddressController.dispose();
    _detailAddressController.dispose();
    _nameController.dispose();
    _phoneController.dispose();
    _sellerPromoController.dispose();
    super.dispose();
  }

  List<CartItem> _resolvedCheckoutItems() {
    if (widget.checkoutItems != null && widget.checkoutItems!.isNotEmpty) {
      return List<CartItem>.from(widget.checkoutItems!);
    }
    return List<CartItem>.from(CartScope.of(context).items);
  }

  int get _checkoutSaleSubtotal =>
      CartScope.of(context).saleSubtotalFor(_resolvedCheckoutItems());

  int get _checkoutPromoDiscount => CartScope.of(context)
      .promoDiscountForSubtotal(_checkoutSaleSubtotal);

  int get _checkoutBonusDeduction => CartScope.of(context)
      .bonusDeductionForSubtotal(_checkoutSaleSubtotal);

  /// Пересчитывается при изменении баланса бонусов (в т.ч. после промокода продавца).
  int get _liveProductsTotal =>
      CartScope.of(context).checkoutTotalFor(_resolvedCheckoutItems());

  bool get _hasReferralDiscount =>
      _referralGoldDiscountPercent > 0 || _referralSilverDiscountPercent > 0;

  int get _referralDiscountRawKrw => sellerReferralDiscountKrw(
        items: _resolvedCheckoutItems(),
        saleSubtotal: _checkoutSaleSubtotal,
        promoDiscount: _checkoutPromoDiscount,
        bonusDeduction: _checkoutBonusDeduction,
        goldDiscountPercent: _referralGoldDiscountPercent,
        silverDiscountPercent: _referralSilverDiscountPercent,
      );

  int get _payableProductsTotal {
    if (!_hasReferralDiscount) return _liveProductsTotal;
    return sellerReferralPayableProductsTotal(
      liveProductsTotal: _liveProductsTotal,
      referralDiscountKrw: _referralDiscountRawKrw,
    );
  }

  int get _referralDiscountAmountKrw {
    if (!_hasReferralDiscount) return 0;
    final payable = _payableProductsTotal;
    return _liveProductsTotal > payable ? _liveProductsTotal - payable : 0;
  }

  Future<void> _applySellerPromo() async {
    final lang = context.langCode;
    final profile = ProfileScope.of(context);
    if (!profile.isAuthenticated) {
      setState(() {
        _sellerPromoInfoMessage =
            checkoutTr(CheckoutStringKeys.sellerPromoSignIn, lang);
        _referralGoldDiscountPercent = 0;
        _referralSilverDiscountPercent = 0;
        _appliedSellerCode = '';
        _appliedSellerName = '';
      });
      return;
    }

    final code = _sellerPromoController.text.trim();
    if (code.isEmpty) {
      setState(() {
        _sellerPromoInfoMessage =
            checkoutTr(CheckoutStringKeys.sellerPromoEmpty, lang);
        _referralGoldDiscountPercent = 0;
        _referralSilverDiscountPercent = 0;
        _appliedSellerCode = '';
        _appliedSellerName = '';
      });
      return;
    }

    setState(() {
      _isApplyingSellerPromo = true;
      _sellerPromoInfoMessage = null;
    });

    try {
      final database = CatalogScope.of(context).database;
      final result = await database.applySellerReferralPromo(code);
      if (!mounted) return;

      if (!result.ok) {
        setState(() {
          _referralGoldDiscountPercent = 0;
          _referralSilverDiscountPercent = 0;
          _appliedSellerCode = '';
          _appliedSellerName = '';
          _sellerPromoInfoMessage = switch (result.errorCode) {
            'not_authenticated' =>
              checkoutTr(CheckoutStringKeys.sellerPromoAuthRequired, lang),
            'invalid_code' =>
              checkoutTr(CheckoutStringKeys.sellerPromoInvalid, lang),
            _ => checkoutTr(CheckoutStringKeys.sellerPromoFailed, lang),
          };
        });
        return;
      }

      if (result.alreadyReferred &&
          result.goldDiscountPercent <= 0 &&
          result.silverDiscountPercent <= 0) {
        setState(() {
          _referralGoldDiscountPercent = 0;
          _referralSilverDiscountPercent = 0;
          _appliedSellerCode = '';
          _appliedSellerName = '';
          _sellerPromoInfoMessage = result.message ??
              checkoutTr(CheckoutStringKeys.sellerPromoAlreadyLinked, lang);
        });
        await profile.refreshWalletFromCloud();
        if (!mounted) return;
        await CartScope.of(context).syncBonusBalanceFromProfile();
        return;
      }

      setState(() {
        _referralGoldDiscountPercent = result.goldDiscountPercent;
        _referralSilverDiscountPercent = result.silverDiscountPercent;
        _appliedSellerCode =
            result.sellerCode ?? SellerItem.normalizePromoCode(code);
        _appliedSellerName = result.sellerName?.trim() ?? '';
        _sellerPromoInfoMessage = _sellerPromoHasDiscount(result)
            ? checkoutTrFormat(CheckoutStringKeys.sellerPromoApplied, lang, {
                'gold': result.goldDiscountPercent,
                'silver': result.silverDiscountPercent,
              })
            : checkoutTr(CheckoutStringKeys.sellerPromoLinked, lang);
      });
      await profile.refreshWalletFromCloud();
      if (!mounted) return;
      await CartScope.of(context).syncBonusBalanceFromProfile();
    } finally {
      if (mounted) setState(() => _isApplyingSellerPromo = false);
    }
  }

  Future<void> _searchAddress() async {
    setState(() {
      _isSearchingAddress = true;
      _validationMessage = null;
    });

    try {
      final postalDraft = _postalCodeController.text.trim();
      final roadDraft = _roadAddressController.text.trim();
      final initialQuery =
          postalDraft.isNotEmpty ? postalDraft : roadDraft;
      final result = await openDaumPostcodePicker(
        context,
        initialQuery: initialQuery,
      );

      if (!mounted) return;
      if (result != null) {
        setState(() {
          _postalCodeController.text = result.postalCode;
          _roadAddressController.text = result.roadAddress;
        });
        unawaited(_persistCachedCheckoutAddress());
      }
    } finally {
      if (mounted) setState(() => _isSearchingAddress = false);
    }
  }

  ShippingAddress _collectShippingAddress() {
    return ShippingAddress(
      postalCode: _postalCodeController.text.trim(),
      roadAddress: _roadAddressController.text.trim(),
      detailAddress: _detailAddressController.text.trim(),
      recipientName: _nameController.text.trim(),
      phone: _phoneController.text.trim(),
      deliveryMethod: _deliveryMethod.name,
    );
  }

  String? _validateForm() {
    if (!_isPickup) {
      final postalCode = _postalCodeController.text.trim();
      if (!RegExp(r'^\d{5}$').hasMatch(postalCode)) {
        return tr(CheckoutStringKeys.errorPostalCode);
      }
      if (_roadAddressController.text.trim().isEmpty) {
        return tr(CheckoutStringKeys.errorRoadAddress);
      }
      if (_detailAddressController.text.trim().isEmpty) {
        return tr(CheckoutStringKeys.errorDetailAddress);
      }
    }
    if (_nameController.text.trim().isEmpty) {
      return tr(CheckoutStringKeys.errorRecipientName);
    }
    if (!KoreanPhoneInputFormatter.isValid(_phoneController.text)) {
      return tr(CheckoutStringKeys.errorPhone);
    }
    return null;
  }

  bool get _hasUnavailableCheckoutLines =>
      _resolvedCheckoutItems().any((item) => item.isUnavailable);

  Future<void> _showUnavailableCartFeedback() async {
    if (!mounted) return;
    final languageCode = context.langCode;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(CheckoutUnavailableMessages.snackBar(languageCode)),
        behavior: SnackBarBehavior.floating,
      ),
    );
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(CheckoutUnavailableMessages.dialogTitle(languageCode)),
          content: Text(CheckoutUnavailableMessages.dialogBody(languageCode)),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(languageCode == 'ko' ? '확인' : 'OK'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _placeOrder() async {
    if (!_checkoutTermsAccepted) {
      setState(
        () => _validationMessage =
            tr(CheckoutStringKeys.checkoutTermsRequired),
      );
      return;
    }

    final error = _validateForm();
    if (error != null) {
      setState(() => _validationMessage = error);
      return;
    }

    final maxAllowedBonus =
        (_checkoutSaleSubtotal * CartController.bonusCheckoutMaxFraction)
            .round();
    if (_checkoutBonusDeduction > maxAllowedBonus) {
      setState(
        () => _validationMessage = checkoutTrFormat(
          CheckoutStringKeys.bonusLimitError,
          context.langCode,
          {'percent': _bonusPercentLabel},
        ),
      );
      return;
    }

    final cart = CartScope.of(context);
    final lineItems = _resolvedCheckoutItems();

    setState(() {
      _validationMessage = null;
      _isValidatingCheckout = true;
    });

    try {
      final validation = widget.checkoutItems == null
          ? await cart.validateCartBeforeCheckout()
          : await cart.validateCheckoutLines(lineItems);
      if (!mounted) return;

      final blocked = !validation.canProceedToPayment ||
          lineItems.any((item) => item.isUnavailable);

      if (blocked) {
        setState(() {});
        await _showUnavailableCartFeedback();
        return;
      }

      final shipping = _collectShippingAddress();
      final profile = ProfileScope.of(context);
      final customerName = profile.user.name.trim().isNotEmpty
          ? profile.user.name.trim()
          : _nameController.text.trim();
      final customerEmail = profile.user.email.trim();

      final tossPaymentRequest = cart.buildTossPaymentRequest(
        items: lineItems,
        customerName: customerName,
        customerEmail: customerEmail,
        userId: profile.user.id,
        languageCode: context.langCode,
        amountKrw: cart.totalFinalPriceFor(lineItems),
      );

      final sellerCode = _appliedSellerCode.trim().isNotEmpty
          ? _appliedSellerCode.trim()
          : (profile.user.referredBySeller?.trim() ?? '');

      final lineItemsForDiscount = lineItems;
      var catalogLineDiscount = 0;
      for (final item in lineItemsForDiscount) {
        final product = item.loadedProduct;
        catalogLineDiscount +=
            (product.oldPrice - product.salePrice) * item.quantity;
      }
      final orderDiscountKrw = catalogLineDiscount +
          _checkoutPromoDiscount +
          _referralDiscountAmountKrw;

      if (!mounted) return;
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => PaymentScreen(
            productsTotalKrw: _payableProductsTotal,
            deliveryFeeKrw: _deliveryFee,
            bonusUsedKrw: _checkoutBonusDeduction,
            discountKrw: orderDiscountKrw,
            shippingAddress: shipping,
            checkoutItems: lineItems,
            sellerCode: sellerCode,
            sellerName: _appliedSellerName,
            tossPaymentRequest: tossPaymentRequest,
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isValidatingCheckout = false);
      }
    }
  }

  String get _orderButtonLabel {
    final base = tr(CheckoutStringKeys.placeOrder);
    final total = formatWon(_payableProductsTotal + _deliveryFee);
    return '$base · $total';
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final cart = CartScope.of(context);

    return ListenableBuilder(
      listenable: cart,
      builder: (context, _) => _buildScaffold(context, bottomInset),
    );
  }

  Widget _buildScaffold(BuildContext context, double bottomInset) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          tr(CheckoutStringKeys.title),
          style: AppTypography.heading(fontSize: 22),
        ),
      ),
      bottomNavigationBar: _CheckoutBottomBar(
        validationMessage: _validationMessage,
        buttonLabel: _orderButtonLabel,
        onPlaceOrder: !_isValidatingCheckout && !_hasUnavailableCheckoutLines
            ? _placeOrder
            : null,
        isLoading: _isValidatingCheckout,
        bottomInset: bottomInset,
        termsAccepted: _checkoutTermsAccepted,
        termsLabel: tr(CheckoutStringKeys.checkoutTermsCheckbox),
        onTermsAcceptedChanged: (value) {
          setState(() {
            _checkoutTermsAccepted = value ?? false;
            if (_checkoutTermsAccepted && _validationMessage != null) {
              _validationMessage = null;
            }
          });
        },
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + bottomInset),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _CheckoutSection(
              title: tr(CheckoutStringKeys.deliveryMethod),
              child: Column(
                children: [
                  _DeliveryOptionTile(
                    title: tr(CheckoutStringKeys.courierTitle),
                    subtitle: tr(CheckoutStringKeys.courierSubtitle),
                    priceLabel: formatKrw(DeliveryMethod.courier.feeKrw),
                    isSelected: _deliveryMethod == DeliveryMethod.courier,
                    onTap: () => setState(
                      () => _deliveryMethod = DeliveryMethod.courier,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _DeliveryOptionTile(
                    title: tr(CheckoutStringKeys.pickupTitle),
                    subtitle: tr(CheckoutStringKeys.pickupSubtitle),
                    priceLabel: tr(CheckoutStringKeys.free),
                    isSelected: _deliveryMethod == DeliveryMethod.pickup,
                    onTap: () => setState(
                      () => _deliveryMethod = DeliveryMethod.pickup,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (!_isPickup) ...[
              _CheckoutSection(
                title: tr(CheckoutStringKeys.deliveryAddress),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      tr(CheckoutStringKeys.postalCode),
                      style: AppTypography.caption(fontWeight: FontWeight.w600)
                          .copyWith(fontSize: 13),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _CheckoutTextField(
                            controller: _postalCodeController,
                            hint: tr(CheckoutStringKeys.postalCodeHint),
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(5),
                            ],
                            onChanged: (_) => _onCheckoutFieldChanged(),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          height: 52,
                          child: ElevatedButton(
                            onPressed:
                                _isSearchingAddress ? null : _searchAddress,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.accent,
                              foregroundColor: AppColors.textOnAccent,
                              disabledBackgroundColor:
                                  AppColors.accent.withValues(alpha: 0.5),
                              elevation: 0,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 20),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: _isSearchingAddress
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AppColors.textOnAccent,
                                    ),
                                  )
                                : Text(
                                    tr(CheckoutStringKeys.search),
                                    style: AppTypography.caption(
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textOnAccent,
                                    ).copyWith(fontSize: 14),
                                  ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      tr(CheckoutStringKeys.daumFallbackHint),
                      style: AppTypography.productMeta().copyWith(fontSize: 12),
                    ),
                    const SizedBox(height: 16),
                    _CheckoutLabeledField(
                      label: tr(CheckoutStringKeys.roadAddress),
                      child: _CheckoutTextField(
                        controller: _roadAddressController,
                        hint: tr(CheckoutStringKeys.roadAddressHint),
                        onChanged: (_) => _onCheckoutFieldChanged(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    _CheckoutLabeledField(
                      label: tr(CheckoutStringKeys.detailAddress),
                      child: _CheckoutTextField(
                        controller: _detailAddressController,
                        hint: tr(CheckoutStringKeys.detailAddressHint),
                        onChanged: (_) => _onCheckoutFieldChanged(),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],
            _CheckoutSection(
              title: tr(CheckoutStringKeys.recipient),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _CheckoutLabeledField(
                    label: tr(CheckoutStringKeys.recipientName),
                    child: _CheckoutTextField(
                      controller: _nameController,
                      hint: tr(CheckoutStringKeys.recipientNameHint),
                      textCapitalization: TextCapitalization.words,
                      onChanged: (_) => _onCheckoutFieldChanged(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _CheckoutLabeledField(
                    label: tr(CheckoutStringKeys.phone),
                    child: _CheckoutTextField(
                      controller: _phoneController,
                      hint: tr(CheckoutStringKeys.phoneHint),
                      keyboardType: TextInputType.phone,
                      inputFormatters: [KoreanPhoneInputFormatter()],
                      onChanged: (_) => _onCheckoutFieldChanged(),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _CheckoutSection(
              title: tr(CheckoutStringKeys.sellerPromoTitle),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: _CheckoutTextField(
                          controller: _sellerPromoController,
                          hint: tr(CheckoutStringKeys.sellerPromoHint),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        height: 52,
                        child: ElevatedButton(
                          onPressed:
                              _isApplyingSellerPromo ? null : _applySellerPromo,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: AppColors.textOnPrimary,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: _isApplyingSellerPromo
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AppColors.textOnPrimary,
                                  ),
                                )
                              : Text(tr(CheckoutStringKeys.apply)),
                        ),
                      ),
                    ],
                  ),
                  if (_sellerPromoInfoMessage != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      _sellerPromoInfoMessage!,
                      style: AppTypography.productMeta().copyWith(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                        height: 1.35,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            _CheckoutSection(
              title: tr(CheckoutStringKeys.orderSummary),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ..._resolvedCheckoutItems().map(
                    (item) {
                      final lang = context.langCode;
                      final name = item.loadedProduct.localizedName(lang);
                      final qtyLabel =
                          item.quantity > 1 ? ' ×${item.quantity}' : '';
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          item.isUnavailable
                              ? '• $name$qtyLabel · ${formatWon(item.lineTotal)} — '
                                  '${tr(CheckoutStringKeys.checkoutItemUnavailable)}'
                              : '• $name$qtyLabel · ${formatWon(item.lineTotal)}',
                          style: AppTypography.productMeta().copyWith(
                            fontSize: 13,
                            color: item.isUnavailable
                                ? AppColors.saleRed
                                : AppColors.textPrimary,
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 8),
                  _SummaryRow(
                    label: tr(CheckoutStringKeys.productsTotal),
                    value: formatWon(_checkoutSaleSubtotal),
                  ),
                  if (_checkoutPromoDiscount > 0) ...[
                    const SizedBox(height: 8),
                    _SummaryRow(
                      label: tr(CheckoutStringKeys.promoLabel),
                      value: '- ${formatWon(_checkoutPromoDiscount)}',
                      valueColor: AppColors.accent,
                    ),
                  ],
                  if (_checkoutBonusDeduction > 0) ...[
                    const SizedBox(height: 8),
                    _SummaryRow(
                      label: checkoutTrFormat(
                        CheckoutStringKeys.bonusSpendLabel,
                        context.langCode,
                        {'percent': _bonusPercentLabel},
                      ),
                      value: '- ${formatWon(_checkoutBonusDeduction)}',
                      valueColor: AppColors.accent,
                    ),
                  ],
                  if (_hasReferralDiscount) ...[
                    const SizedBox(height: 8),
                    _SummaryRow(
                      label: checkoutTrFormat(
                        CheckoutStringKeys.referralDiscountLabel,
                        context.langCode,
                        {
                          'gold': _referralGoldDiscountPercent,
                          'silver': _referralSilverDiscountPercent,
                        },
                      ),
                      value: '- ${formatWon(_referralDiscountAmountKrw)}',
                      valueColor: AppColors.accent,
                    ),
                  ],
                  const SizedBox(height: 8),
                  _SummaryRow(
                    label: tr(CheckoutStringKeys.cashbackEarn),
                    value: formatWon(
                      loyaltyCashbackKrw(_payableProductsTotal),
                      showPlusSign: true,
                    ),
                    valueColor: AppColors.accent,
                  ),
                  const SizedBox(height: 8),
                  _SummaryRow(
                    label: tr(CheckoutStringKeys.payableProducts),
                    value: formatWon(_payableProductsTotal),
                    valueColor: AppColors.textPrimary,
                  ),
                  const SizedBox(height: 8),
                  _SummaryRow(
                    label: tr(CheckoutStringKeys.deliveryFee),
                    value: _deliveryMethod.isFree
                        ? tr(CheckoutStringKeys.free)
                        : formatKrw(_deliveryFee),
                    valueColor: _deliveryMethod.isFree
                        ? AppColors.accent
                        : AppColors.textPrimary,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            const MerchantLegalCompactFooter(),
            const SizedBox(height: 100),
          ],
        ),
      ),
    );
  }
}

class _CheckoutSection extends StatelessWidget {
  const _CheckoutSection({
    required this.title,
    required this.child,
  });

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: AppTypography.heading(fontSize: 18)),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

class _CheckoutLabeledField extends StatelessWidget {
  const _CheckoutLabeledField({
    required this.label,
    required this.child,
  });

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          label,
          style: AppTypography.caption(fontWeight: FontWeight.w600)
              .copyWith(fontSize: 13),
        ),
        const SizedBox(height: 8),
        child,
      ],
    );
  }
}

class _CheckoutTextField extends StatelessWidget {
  const _CheckoutTextField({
    required this.controller,
    required this.hint,
    this.keyboardType,
    this.inputFormatters,
    this.textCapitalization = TextCapitalization.none,
    this.onChanged,
  });

  final TextEditingController controller;
  final String hint;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final TextCapitalization textCapitalization;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      textCapitalization: textCapitalization,
      onChanged: onChanged,
      style: AppTypography.productMeta().copyWith(fontSize: 14),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: AppTypography.productMeta().copyWith(
          fontSize: 14,
          color: AppColors.textSecondary,
        ),
        filled: true,
        fillColor: AppColors.background,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.accent, width: 1.5),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.border),
        ),
      ),
    );
  }
}

class _DeliveryOptionTile extends StatelessWidget {
  const _DeliveryOptionTile({
    required this.title,
    required this.subtitle,
    required this.priceLabel,
    required this.isSelected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final String priceLabel;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isSelected
          ? AppColors.accent.withValues(alpha: 0.08)
          : AppColors.background,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? AppColors.accent : AppColors.border,
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(
                isSelected
                    ? Icons.radio_button_checked
                    : Icons.radio_button_off,
                color: isSelected ? AppColors.accent : AppColors.textSecondary,
                size: 22,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTypography.caption(fontWeight: FontWeight.w700)
                          .copyWith(fontSize: 15),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: AppTypography.productMeta().copyWith(fontSize: 12),
                    ),
                  ],
                ),
              ),
              Text(
                priceLabel,
                style: AppTypography.price(
                  fontSize: 14,
                  color: isSelected ? AppColors.accent : AppColors.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: AppTypography.productMeta().copyWith(fontSize: 14),
        ),
        Text(
          value,
          style: AppTypography.price(
            fontSize: 14,
            color: valueColor ?? AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}

class _CheckoutBottomBar extends StatelessWidget {
  const _CheckoutBottomBar({
    required this.validationMessage,
    required this.buttonLabel,
    required this.onPlaceOrder,
    required this.isLoading,
    required this.bottomInset,
    required this.termsAccepted,
    required this.termsLabel,
    required this.onTermsAcceptedChanged,
  });

  final String? validationMessage;
  final String buttonLabel;
  final Future<void> Function()? onPlaceOrder;
  final bool isLoading;
  final double bottomInset;
  final bool termsAccepted;
  final String termsLabel;
  final ValueChanged<bool?> onTermsAcceptedChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(16, 12, 16, 16 + bottomInset),
      decoration: const BoxDecoration(
        color: AppColors.background,
        border: Border(top: BorderSide(color: AppColors.border)),
        boxShadow: [
          BoxShadow(
            color: Color(0x0A000000),
            blurRadius: 12,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CheckboxListTile(
              value: termsAccepted,
              onChanged: onTermsAcceptedChanged,
              activeColor: AppColors.primary,
              checkColor: AppColors.textOnPrimary,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(
                termsLabel,
                style: AppTypography.productMeta().copyWith(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  height: 1.35,
                ),
              ),
            ),
            if (validationMessage != null) ...[
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppColors.saleRed.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.saleRed.withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.info_outline_rounded,
                      size: 18,
                      color: AppColors.saleRed,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        validationMessage!,
                        style: AppTypography.caption(
                          color: AppColors.saleRed,
                          fontWeight: FontWeight.w500,
                        ).copyWith(fontSize: 12, height: 1.35),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            SizedBox(
              height: 50,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  gradient: const LinearGradient(
                    colors: [AppColors.primary, AppColors.bannerDark],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.accent.withValues(alpha: 0.25),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: ElevatedButton(
                  onPressed:
                      onPlaceOrder == null || isLoading || !termsAccepted
                      ? null
                      : () => unawaited(onPlaceOrder!()),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    foregroundColor: AppColors.accent,
                    disabledForegroundColor:
                        AppColors.accent.withValues(alpha: 0.45),
                    shadowColor: Colors.transparent,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: isLoading
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.accent,
                          ),
                        )
                      : Text(
                          buttonLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.caption(
                            color: AppColors.accent,
                            fontWeight: FontWeight.w700,
                          ).copyWith(fontSize: 15),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
