/// Application-wide constants.
abstract final class AppConstants {
  static const String appName = 'Dr. Jewelry';
  static const String appTagline = 'Вечная элегантность, созданная для вас';

  static const String storefrontReferralBase =
      'https://mrvk2018.github.io/dr.jewelery/';

  static String sellerReferralLink(String promoCode) =>
      '$storefrontReferralBase?ref=${promoCode.trim()}';
}
