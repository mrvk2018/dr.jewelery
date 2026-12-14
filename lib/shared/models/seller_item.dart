/// Запись картотеки продавцов / блогеров (промокод реферальной системы).
class SellerItem {
  /// Системная учётка администратора (код короче 6 символов).
  static const systemAdminPromoCode = 'ADMIN';

  SellerItem({
    required this.promoCode,
    required this.name,
    this.isActive = true,
    this.buyerBonusKrw = 0,
    this.buyerBonusPercent = 0,
    this.goldCommissionPercent = 0,
    this.silverCommissionPercent = 0,
    this.appGoldCommissionPercent = 0,
    this.appSilverCommissionPercent = 0,
    this.appGoldBuyerDiscountPercent = 0,
    this.appSilverBuyerDiscountPercent = 0,
    this.phone,
    this.messengerContact,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  final String promoCode;
  final String name;
  final bool isActive;
  final int buyerBonusKrw;
  final int buyerBonusPercent;
  final double goldCommissionPercent;
  final double silverCommissionPercent;
  final double appGoldCommissionPercent;
  final double appSilverCommissionPercent;
  final double appGoldBuyerDiscountPercent;
  final double appSilverBuyerDiscountPercent;
  final String? phone;
  final String? messengerContact;
  final DateTime createdAt;

  bool get isSystemAdmin =>
      normalizePromoCode(promoCode) == systemAdminPromoCode;

  SellerItem copyWith({
    String? promoCode,
    String? name,
    bool? isActive,
    int? buyerBonusKrw,
    int? buyerBonusPercent,
    double? goldCommissionPercent,
    double? silverCommissionPercent,
    double? appGoldCommissionPercent,
    double? appSilverCommissionPercent,
    double? appGoldBuyerDiscountPercent,
    double? appSilverBuyerDiscountPercent,
    String? phone,
    String? messengerContact,
    DateTime? createdAt,
  }) {
    return SellerItem(
      promoCode: promoCode ?? this.promoCode,
      name: name ?? this.name,
      isActive: isActive ?? this.isActive,
      buyerBonusKrw: buyerBonusKrw ?? this.buyerBonusKrw,
      buyerBonusPercent: buyerBonusPercent ?? this.buyerBonusPercent,
      goldCommissionPercent:
          goldCommissionPercent ?? this.goldCommissionPercent,
      silverCommissionPercent:
          silverCommissionPercent ?? this.silverCommissionPercent,
      appGoldCommissionPercent:
          appGoldCommissionPercent ?? this.appGoldCommissionPercent,
      appSilverCommissionPercent:
          appSilverCommissionPercent ?? this.appSilverCommissionPercent,
      appGoldBuyerDiscountPercent:
          appGoldBuyerDiscountPercent ?? this.appGoldBuyerDiscountPercent,
      appSilverBuyerDiscountPercent:
          appSilverBuyerDiscountPercent ?? this.appSilverBuyerDiscountPercent,
      phone: phone ?? this.phone,
      messengerContact: messengerContact ?? this.messengerContact,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'promoCode': promoCode,
        'name': name,
        'isActive': isActive,
        'buyerBonusKrw': buyerBonusKrw,
        'buyerBonusPercent': buyerBonusPercent,
        'goldCommissionPercent': goldCommissionPercent,
        'silverCommissionPercent': silverCommissionPercent,
        'appGoldCommissionPercent': appGoldCommissionPercent,
        'appSilverCommissionPercent': appSilverCommissionPercent,
        'appGoldBuyerDiscountPercent': appGoldBuyerDiscountPercent,
        'appSilverBuyerDiscountPercent': appSilverBuyerDiscountPercent,
        if (phone != null) 'phone': phone,
        if (messengerContact != null) 'messengerContact': messengerContact,
        'createdAt': createdAt.toIso8601String(),
      };

  factory SellerItem.fromJson(Map<String, dynamic> json) {
    return SellerItem(
      promoCode: json['promoCode'] as String,
      name: json['name'] as String,
      isActive: json['isActive'] as bool? ?? true,
      buyerBonusKrw: (json['buyerBonusKrw'] as num?)?.toInt() ?? 0,
      buyerBonusPercent: (json['buyerBonusPercent'] as num?)?.toInt() ?? 0,
      goldCommissionPercent:
          (json['goldCommissionPercent'] as num?)?.toDouble() ?? 0,
      silverCommissionPercent:
          (json['silverCommissionPercent'] as num?)?.toDouble() ?? 0,
      appGoldCommissionPercent:
          (json['appGoldCommissionPercent'] as num?)?.toDouble() ?? 0,
      appSilverCommissionPercent:
          (json['appSilverCommissionPercent'] as num?)?.toDouble() ?? 0,
      appGoldBuyerDiscountPercent:
          (json['appGoldBuyerDiscountPercent'] as num?)?.toDouble() ?? 0,
      appSilverBuyerDiscountPercent:
          (json['appSilverBuyerDiscountPercent'] as num?)?.toDouble() ?? 0,
      phone: json['phone'] as String?,
      messengerContact: json['messengerContact'] as String?,
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }

  static double? parseCommissionPercentInput(String raw) {
    final normalized = raw.trim().replaceAll(',', '.');
    if (normalized.isEmpty) return 0;
    return double.tryParse(normalized);
  }

  static String normalizePromoCode(String raw) =>
      raw.trim().toUpperCase().replaceAll(RegExp(r'\s+'), '');

  /// Те же проценты, что считает `apply_seller_referral_promo`.
  bool get _usesAppBuyerDiscount =>
      appGoldBuyerDiscountPercent > 0 || appSilverBuyerDiscountPercent > 0;

  int get storefrontGoldDiscountPercent => _usesAppBuyerDiscount
      ? appGoldBuyerDiscountPercent.round()
      : buyerBonusPercent;

  int get storefrontSilverDiscountPercent => _usesAppBuyerDiscount
      ? appSilverBuyerDiscountPercent.round()
      : buyerBonusPercent;
}