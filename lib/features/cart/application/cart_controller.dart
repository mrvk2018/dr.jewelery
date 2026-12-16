import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/services/database_service.dart';
import '../../../shared/models/bonus_and_promo_stats.dart';
import '../../../core/utils/round_krw_up_1000.dart';
import '../../../shared/models/product_item.dart';
import '../../../shared/models/seller_item.dart';
import '../../checkout/domain/checkout_seller_referral_discount.dart';
import '../data/local_cart_service.dart';
import '../../payment/domain/models/toss_payment_request.dart';
import '../domain/models/cart_checkout_validation.dart';
import '../domain/models/cart_item.dart';

enum CartPromoStatus {
  idle,
  checking,
  builtinApplied,
  sellerApplied,
  notFound,
  alreadyLinked,
  lookupFailed,
}

/// Глобальное состояние корзины с автосохранением на устройстве.
class CartController extends ChangeNotifier {
  static double bonusCheckoutMaxPercent =
      BonusAndPromoStats.defaults.bonusCheckoutMaxPercent;

  static double get bonusCheckoutMaxFraction => bonusCheckoutMaxPercent / 100.0;

  static Future<void> refreshBonusCheckoutSettings(DatabaseService database) async {
    final stats = await database.getBonusAndPromoStats();
    bonusCheckoutMaxPercent = stats.bonusCheckoutMaxPercent;
  }

  static const _blockedCatalogStatuses = {'sold', 'reserved', 'hidden'};

  CartController(
    this._database, {
    required LocalCartService localCart,
    this.availableBonuses = 0,
  }) : _localCart = localCart;

  final DatabaseService _database;
  final LocalCartService _localCart;
  final List<CartItem> _items = [];

  String promoCode = '';
  CartPromoStatus promoStatus = CartPromoStatus.idle;
  String sellerPromoName = '';
  int sellerGoldDiscountPercent = 0;
  int sellerSilverDiscountPercent = 0;
  bool useBonuses = false;
  Timer? _promoTimer;
  int _promoGeneration = 0;
  int availableBonuses;

  List<CartItem> get cartItems => List.unmodifiable(_items);

  /// Совместимость с существующим UI.
  List<CartItem> get items => cartItems;

  int get itemCount => _items.fold(0, (sum, item) => sum + item.quantity);

  int get totalOriginalPrice =>
      _items.fold(0, (sum, item) => sum + item.lineOriginalTotal);

  int get totalFinalPrice =>
      _items.fold(0, (sum, item) => sum + item.lineTotal);

  int totalFinalPriceFor(Iterable<CartItem> items) => saleSubtotalFor(items);

  int get subtotal => totalOriginalPrice;

  int get saleSubtotal => totalFinalPrice;

  int get discountTotal => subtotal - saleSubtotal;

  int get promoDiscount => promoDiscountForSubtotal(saleSubtotal);

  int get maxBonusDeduction =>
      (saleSubtotal * bonusCheckoutMaxFraction).round();

  int get bonusDeduction => bonusDeductionForSubtotal(saleSubtotal);

  int get total => checkoutTotalFor(_items);

  bool get hasUnavailableItems => _items.any((item) => item.isUnavailable);

  int saleSubtotalFor(Iterable<CartItem> items) =>
      items.fold(0, (sum, item) => sum + item.lineTotal);

  int promoDiscountForSubtotal(int saleSubtotal) {
    final code = promoCode.trim().toUpperCase();
    if (code.isEmpty) return 0;
    if (code == 'DRJEWELRY' || code == 'VIP') {
      return (saleSubtotal * 0.05).round();
    }
    return 0;
  }

  int bonusDeductionForSubtotal(int saleSubtotal) {
    if (!useBonuses) return 0;
    final cap = (saleSubtotal * bonusCheckoutMaxFraction).round();
    final maxDeduct = availableBonuses < cap ? availableBonuses : cap;
    return maxDeduct;
  }

  int checkoutTotalFor(Iterable<CartItem> items) {
    final list = items.toList();
    if (list.isEmpty) return 0;
    final sale = saleSubtotalFor(list);
    final promo = promoDiscountForSubtotal(sale);
    final bonus = bonusDeductionForSubtotal(sale);
    final result = sale - promo - bonus;
    if (result < 0) return 0;
    return roundKrwUpTo1000(result);
  }

  bool get hasAppliedSellerPromo => promoStatus == CartPromoStatus.sellerApplied;

  int sellerDiscountKrwFor(Iterable<CartItem> items) {
    if (!hasAppliedSellerPromo) return 0;
    final list = items.toList();
    final sale = saleSubtotalFor(list);
    return sellerReferralDiscountKrw(
      items: list,
      saleSubtotal: sale,
      promoDiscount: promoDiscountForSubtotal(sale),
      bonusDeduction: bonusDeductionForSubtotal(sale),
      goldDiscountPercent: sellerGoldDiscountPercent,
      silverDiscountPercent: sellerSilverDiscountPercent,
    );
  }

  int payableTotalFor(Iterable<CartItem> items) {
    final live = checkoutTotalFor(items);
    final raw = sellerDiscountKrwFor(items);
    if (raw <= 0) return live;
    return sellerReferralPayableProductsTotal(
      liveProductsTotal: live,
      referralDiscountKrw: raw,
    );
  }

  @override
  void dispose() {
    _promoTimer?.cancel();
    super.dispose();
  }

  Future<void> load() async {
    await refreshBonusCheckoutSettings(_database);
    final snapshot = await _localCart.loadSnapshot();
    if (snapshot == null) {
      final legacy = await _database.loadCartSnapshot();
      if (legacy != null) {
        await _hydrateFromLegacySnapshot(legacy);
        return;
      }
      return;
    }

    _items
      ..clear()
      ..addAll(
        snapshot.items
            .where((item) => item.product != null && item.product!.stockQuantity > 0)
            .map(_clampToStock),
      );
    promoCode = snapshot.promoCode;
    useBonuses = snapshot.useBonuses;
    final authUserId = await _database.currentAuthUserId();
    if (authUserId != null) {
      availableBonuses = await _database.fetchBonusBalanceForCurrentUser();
    } else {
      availableBonuses = snapshot.availableBonuses;
    }
    notifyListeners();
    _schedulePromoResolve();
  }

  Future<void> _hydrateFromLegacySnapshot(Map<String, dynamic> legacy) async {
    final rawItems = legacy['items'];
    _items
      ..clear()
      ..addAll(
        (rawItems is List ? rawItems : const [])
            .whereType<Map>()
            .map((item) => CartItem.fromLegacyJson(Map<String, dynamic>.from(item)))
            .where((item) => item.product != null && item.product!.stockQuantity > 0)
            .map(_clampToStock),
      );
    promoCode = legacy['promoCode'] as String? ?? '';
    useBonuses = legacy['useBonuses'] as bool? ?? false;
    final authUserId = await _database.currentAuthUserId();
    if (authUserId != null) {
      availableBonuses = await _database.fetchBonusBalanceForCurrentUser();
    } else {
      availableBonuses = legacy['availableBonuses'] as int? ?? availableBonuses;
    }
    notifyListeners();
    await _persist();
    _schedulePromoResolve();
  }

  void addToCart(ProductItem product, String size) {
    if (product.stockQuantity <= 0) return;
    final sizeToken = CartItem.normalizeSize(size);
    final id = CartItem.composeId(sku: product.sku, selectedSize: sizeToken);
    final existing = _items.where((item) => item.id == id).firstOrNull;
    if (existing != null) {
      if (existing.quantity >= product.stockQuantity) return;
      existing.quantity++;
      existing.product = product;
      existing.isUnavailable = false;
    } else {
      _items.add(
        CartItem.fromProduct(
          product: product,
          selectedSize: sizeToken,
        ),
      );
    }
    _notifyAndPersist();
  }

  void addProduct({
    required ProductItem product,
    double? selectedSize,
  }) {
    addToCart(product, selectedSize?.toString() ?? '');
  }

  void removeFromCart(String cartItemId) {
    _items.removeWhere((item) => item.id == cartItemId);
    _notifyAndPersist();
  }

  void removeItem(String cartKey) => removeFromCart(cartKey);

  void incrementQuantity(String cartItemId) {
    final item = _items.where((entry) => entry.id == cartItemId).firstOrNull;
    if (item == null || item.product == null) return;
    if (item.quantity >= item.product!.stockQuantity) return;
    item.quantity++;
    _notifyAndPersist();
  }

  void decrementQuantity(String cartItemId) {
    final item = _items.where((entry) => entry.id == cartItemId).firstOrNull;
    if (item == null) return;
    if (item.quantity <= 1) {
      removeFromCart(cartItemId);
      return;
    }
    item.quantity--;
    _notifyAndPersist();
  }

  CartItem _clampToStock(CartItem item) {
    final product = item.product;
    if (product == null) return item;
    final maxQty = product.stockQuantity;
    if (item.quantity > maxQty) {
      item.quantity = maxQty;
    }
    if (item.quantity < 1) {
      item.quantity = 1;
    }
    return item;
  }

  void setPromoCode(String value) {
    promoCode = value;
    _clearSellerPromo();
    promoStatus = CartPromoStatus.idle;
    _notifyAndPersist();
    _schedulePromoResolve();
  }

  /// Постоянная привязка к продавцу из профиля или deep link (?ref=промокод).
  Future<void> syncSavedSellerPromo(String? sellerCode) async {
    final saved = SellerItem.normalizePromoCode(sellerCode ?? '');
    if (saved.isEmpty) return;
    final current = SellerItem.normalizePromoCode(promoCode);
    if (_isBuiltinPromo(current)) return;
    if (promoStatus == CartPromoStatus.sellerApplied &&
        current.isNotEmpty &&
        current != saved) {
      return;
    }
    if (promoStatus == CartPromoStatus.builtinApplied) return;
    if (current == saved &&
        (promoStatus == CartPromoStatus.sellerApplied ||
            promoStatus == CartPromoStatus.checking)) {
      return;
    }
    promoCode = saved;
    promoStatus = CartPromoStatus.idle;
    _notifyAndPersist();
    _schedulePromoResolve();
  }

  void _clearSellerPromo() {
    sellerPromoName = '';
    sellerGoldDiscountPercent = 0;
    sellerSilverDiscountPercent = 0;
  }

  void _schedulePromoResolve() {
    _promoTimer?.cancel();
    final generation = ++_promoGeneration;
    final code = SellerItem.normalizePromoCode(promoCode);
    if (code.isEmpty) return;
    _promoTimer = Timer(const Duration(milliseconds: 450), () {
      unawaited(_resolvePromo(generation, code));
    });
  }

  bool _isBuiltinPromo(String code) => code == 'DRJEWELRY' || code == 'VIP';

  Future<void> _resolvePromo(int generation, String code) async {
    if (generation != _promoGeneration) return;
    if (SellerItem.normalizePromoCode(promoCode) != code) return;
    if (_isBuiltinPromo(code)) {
      _clearSellerPromo();
      promoStatus = CartPromoStatus.builtinApplied;
      _notifyAndPersist();
      return;
    }
    if (code.length < 6) {
      _clearSellerPromo();
      promoStatus = CartPromoStatus.idle;
      notifyListeners();
      return;
    }
    promoStatus = CartPromoStatus.checking;
    notifyListeners();
    try {
      final userId = await _database.currentAuthUserId();
      if (generation != _promoGeneration) return;
      if (userId != null) {
        final result = await _database.applySellerReferralPromo(code);
        if (generation != _promoGeneration) return;
        if (!result.ok) {
          _clearSellerPromo();
          promoStatus = result.errorCode == 'invalid_code'
              ? CartPromoStatus.notFound
              : CartPromoStatus.lookupFailed;
        } else if (result.alreadyReferred &&
            result.goldDiscountPercent <= 0 &&
            result.silverDiscountPercent <= 0) {
          _clearSellerPromo();
          promoStatus = CartPromoStatus.alreadyLinked;
        } else {
          sellerGoldDiscountPercent = result.goldDiscountPercent;
          sellerSilverDiscountPercent = result.silverDiscountPercent;
          sellerPromoName = (result.sellerName ?? '').trim().isEmpty
              ? code
              : result.sellerName!.trim();
          promoStatus = CartPromoStatus.sellerApplied;
        }
      } else {
        final seller = await _database.findActiveSellerByPromoCode(code);
        if (generation != _promoGeneration) return;
        if (seller == null) {
          _clearSellerPromo();
          promoStatus = CartPromoStatus.notFound;
        } else {
          sellerGoldDiscountPercent = seller.storefrontGoldDiscountPercent;
          sellerSilverDiscountPercent = seller.storefrontSilverDiscountPercent;
          sellerPromoName = seller.name.trim().isEmpty ? code : seller.name.trim();
          promoStatus = CartPromoStatus.sellerApplied;
        }
      }
    } catch (_) {
      if (generation != _promoGeneration) return;
      _clearSellerPromo();
      promoStatus = CartPromoStatus.lookupFailed;
    }
    _notifyAndPersist();
  }

  void setUseBonuses(bool value) {
    useBonuses = value;
    _notifyAndPersist();
  }

  void setAvailableBonuses(int value) {
    availableBonuses = value;
    _notifyAndPersist();
  }

  Future<void> syncBonusBalanceFromProfile() async {
    final authUserId = await _database.currentAuthUserId();
    if (authUserId == null) {
      availableBonuses = 0;
      useBonuses = false;
    } else {
      availableBonuses = await _database.fetchBonusBalanceForCurrentUser();
    }
    notifyListeners();
    await _persist();
  }

  void clearCart() {
    _items.clear();
    promoCode = '';
    _clearSellerPromo();
    promoStatus = CartPromoStatus.idle;
    _promoTimer?.cancel();
    _promoGeneration++;
    useBonuses = false;
    _notifyAndPersist();
  }

  void clear() => clearCart();

  /// Проверка всей корзины перед оплатой.
  Future<CartCheckoutValidation> validateCartBeforeCheckout() =>
      validateCheckoutLines(_items);

  /// Проверка выбранных позиций checkout / buy-now по Supabase.
  Future<CartCheckoutValidation> validateCheckoutLines(
    Iterable<CartItem> lines,
  ) async {
    final scoped = lines.toList();
    if (scoped.isEmpty) {
      return const CartCheckoutValidation(
        canProceedToPayment: false,
        unavailableItemIds: [],
      );
    }

    for (final item in scoped) {
      item.isUnavailable = false;
    }

    final productIds = scoped
        .map((item) => item.productId)
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList();
    if (productIds.isEmpty) {
      return const CartCheckoutValidation(
        canProceedToPayment: false,
        unavailableItemIds: [],
      );
    }

    final liveProducts =
        await _database.getProductsByIds(productIds, activeOnly: false);
    final liveById = {for (final product in liveProducts) product.id: product};

    final unavailableIds = <String>[];

    for (final item in scoped) {
      final live = liveById[item.productId];
      if (live == null) {
        item.isUnavailable = true;
        unavailableIds.add(item.id);
        _mirrorLineStateToCart(item);
        continue;
      }

      item.product = live;
      final status = live.catalogStatus.trim().toLowerCase();
      if (_blockedCatalogStatuses.contains(status)) {
        item.isUnavailable = true;
        unavailableIds.add(item.id);
      } else if (!live.isCatalogPurchasable) {
        item.isUnavailable = true;
        unavailableIds.add(item.id);
      }
      _mirrorLineStateToCart(item);
    }

    notifyListeners();
    await _persist();

    return CartCheckoutValidation(
      canProceedToPayment: unavailableIds.isEmpty,
      unavailableItemIds: unavailableIds,
    );
  }

  void _mirrorLineStateToCart(CartItem line) {
    final index = _items.indexWhere((entry) => entry.id == line.id);
    if (index < 0) return;
    _items[index].isUnavailable = line.isUnavailable;
    _items[index].product = line.product;
  }

  /// Сборка Toss payload по валидным строкам корзины.
  TossPaymentRequest buildTossPaymentRequest({
    required Iterable<CartItem> items,
    required String customerName,
    required String customerEmail,
    String? userId,
    String languageCode = 'ko',
    int? amountKrw,
  }) {
    final validLines =
        items.where((item) => !item.isUnavailable && item.product != null).toList();
    final amount = amountKrw ?? totalFinalPriceFor(validLines);

    return TossPaymentRequest(
      orderId: TossPaymentRequest.generateOrderId(userId: userId),
      orderName: TossPaymentRequest.buildOrderName(
        items: validLines,
        languageCode: languageCode,
      ),
      amount: amount,
      customerName: customerName.trim(),
      customerEmail: customerEmail.trim(),
      lineItems: validLines,
    );
  }

  void _notifyAndPersist() {
    notifyListeners();
    unawaited(_persist());
  }

  Future<void> _persist() {
    return _localCart.saveSnapshot(
      CartLocalSnapshot(
        items: List<CartItem>.from(_items),
        promoCode: promoCode,
        useBonuses: useBonuses,
        availableBonuses: availableBonuses,
      ),
    );
  }
}

extension _FirstOrNull<E> on Iterable<E> {
  E? get firstOrNull {
    final iterator = this.iterator;
    if (!iterator.moveNext()) return null;
    return iterator.current;
  }
}
