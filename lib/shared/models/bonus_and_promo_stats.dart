/// Снимок настроек бонусов и акции «первые 50» (`get_bonus_and_promo_stats`).
class BonusAndPromoStats {
  const BonusAndPromoStats({
    required this.bonusCheckoutMaxPercent,
    required this.promoFirstSubscribersEnabled,
    required this.promoFirstSubscribersLimit,
    required this.promoFirstSubscribersAmount,
    required this.promoFirstSubscribersClaimed,
    required this.promoFirstSubscribersRemaining,
  });

  final double bonusCheckoutMaxPercent;
  final bool promoFirstSubscribersEnabled;
  final int promoFirstSubscribersLimit;
  final int promoFirstSubscribersAmount;
  final int promoFirstSubscribersClaimed;
  final int promoFirstSubscribersRemaining;

  static const defaults = BonusAndPromoStats(
    bonusCheckoutMaxPercent: 8.0,
    promoFirstSubscribersEnabled: true,
    promoFirstSubscribersLimit: 50,
    promoFirstSubscribersAmount: 50000,
    promoFirstSubscribersClaimed: 0,
    promoFirstSubscribersRemaining: 50,
  );

  factory BonusAndPromoStats.fromJson(Map<String, dynamic> json) {
    return BonusAndPromoStats(
      bonusCheckoutMaxPercent:
          (json['bonus_checkout_max_percent'] as num?)?.toDouble() ?? 8.0,
      promoFirstSubscribersEnabled:
          json['promo_first_subscribers_enabled'] as bool? ?? true,
      promoFirstSubscribersLimit:
          (json['promo_first_subscribers_limit'] as num?)?.toInt() ?? 50,
      promoFirstSubscribersAmount:
          (json['promo_first_subscribers_amount'] as num?)?.toInt() ?? 50000,
      promoFirstSubscribersClaimed:
          (json['promo_first_subscribers_claimed'] as num?)?.toInt() ?? 0,
      promoFirstSubscribersRemaining:
          (json['promo_first_subscribers_remaining'] as num?)?.toInt() ?? 50,
    );
  }

  BonusAndPromoStats copyWith({
    double? bonusCheckoutMaxPercent,
    bool? promoFirstSubscribersEnabled,
    int? promoFirstSubscribersLimit,
    int? promoFirstSubscribersAmount,
    int? promoFirstSubscribersClaimed,
    int? promoFirstSubscribersRemaining,
  }) {
    return BonusAndPromoStats(
      bonusCheckoutMaxPercent:
          bonusCheckoutMaxPercent ?? this.bonusCheckoutMaxPercent,
      promoFirstSubscribersEnabled:
          promoFirstSubscribersEnabled ?? this.promoFirstSubscribersEnabled,
      promoFirstSubscribersLimit:
          promoFirstSubscribersLimit ?? this.promoFirstSubscribersLimit,
      promoFirstSubscribersAmount:
          promoFirstSubscribersAmount ?? this.promoFirstSubscribersAmount,
      promoFirstSubscribersClaimed:
          promoFirstSubscribersClaimed ?? this.promoFirstSubscribersClaimed,
      promoFirstSubscribersRemaining: promoFirstSubscribersRemaining ??
          this.promoFirstSubscribersRemaining,
    );
  }
}