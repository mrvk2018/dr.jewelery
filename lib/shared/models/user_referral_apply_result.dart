/// Ответ RPC apply_user_referral_code.
class UserReferralApplyResult {
  const UserReferralApplyResult({
    required this.ok,
    this.errorCode,
    this.bonusAdded = 0,
  });

  final bool ok;
  final String? errorCode;
  final int bonusAdded;

  factory UserReferralApplyResult.fromJson(Map<String, dynamic> json) {
    return UserReferralApplyResult(
      ok: json['ok'] == true,
      errorCode: json['error'] as String?,
      bonusAdded: (json['bonus_added'] as num?)?.toInt() ?? 0,
    );
  }
}
