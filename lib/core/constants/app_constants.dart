/// Application-wide constants.
abstract final class AppConstants {
  static const String appName = 'Dr. Jewelry';
  static const String appTagline = 'Вечная элегантность, созданная для вас';

  static const String storefrontReferralBase =
      'https://mrvk2018.github.io/dr.jewelery/';

  static String sellerReferralLink(String promoCode) =>
      '$storefrontReferralBase?ref=${promoCode.trim()}';

  static const String googlePlayStoreUrl =
      'https://play.google.com/store/apps/details?id=com.jewelrysunlight.jewelry_sunlight_store';
}
