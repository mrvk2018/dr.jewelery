/// Публичный client key Payment Widget v2 (Toss live).
abstract final class TossPaymentsConfig {
  static const tossClientKey = 'live_gck_QbgMGZzorzeXBJWY4QlVl5E1em4';

  /// HTTPS return URLs для Toss SDK v2 на Android/iOS (Live требует http(s), не custom scheme).
  static const mobilePaymentReturnOrigin = 'https://drjewelry-store.github.io';

  static String get mobileSuccessRedirectUrl =>
      '$mobilePaymentReturnOrigin/payment/success';

  static String get mobileFailRedirectUrl =>
      '$mobilePaymentReturnOrigin/payment/fail';

  /// App-to-App возврат из банковских приложений (intent-filter в AndroidManifest).
  static const nativeAppSchemeSuccessUrl = 'drjewelry://payment/success';
  static const nativeAppSchemeFailUrl = 'drjewelry://payment/fail';
}