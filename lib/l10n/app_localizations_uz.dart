// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Uzbek (`uz`).
class AppLocalizationsUz extends AppLocalizations {
  AppLocalizationsUz([String locale = 'uz']) : super(locale);

  @override
  String get appTitle => 'Dr. Jewelry';

  @override
  String get appTagline => 'Siz uchun yaratilgan abadiy nafislik';

  @override
  String get home => 'Bosh sahifa';

  @override
  String get catalog => 'Katalog';

  @override
  String get cart => 'Savat';

  @override
  String get favorites => 'Sevimlilar';

  @override
  String get favoritesEmptyTitle => 'Sevimlilar hali yo\'q';

  @override
  String get favoritesEmptySubtitle =>
      'Taqinchoq kartasidagi yurakchani bosing — u shu yerda paydo bo\'ladi';

  @override
  String get profile => 'Profil';

  @override
  String get support => 'Yordam';

  @override
  String get addToCart => 'Savatga qo\'shish';

  @override
  String get outOfStock => 'Mavjud emas';

  @override
  String get continueOnboarding => 'Davom etish';

  @override
  String get translateAllLanguages => 'Barcha tillarga tarjima qilish (AI)';

  @override
  String get translating => 'Tarjima qilinmoqda...';

  @override
  String get translationDone =>
      'Tarjimalar to\'ldirildi — tekshiring va tahrirlang';

  @override
  String get productNameRu => 'Nomi (RU)';

  @override
  String get productDescriptionRu => 'Tavsif (RU)';

  @override
  String get translationsTitle => 'Tarjimalar (KO / EN / UZ / KK)';

  @override
  String get languageKo => '한국어 (KO)';

  @override
  String get languageEn => 'English (EN)';

  @override
  String get languageUz => 'O\'zbekcha (UZ)';

  @override
  String get languageKk => 'Қазақша (KK)';

  @override
  String get homeRecommendedTitle => 'Siz uchun tavsiyalar';

  @override
  String get homePromoTitle => 'ULKAN\nCHEGIRMALAR';

  @override
  String get homePromoSubtitle => 'Maxsus narxlardagi eksklyuziv taqinchoqlar';

  @override
  String get homePromoBadge => 'CHEKLANGAN TAKLIF';

  @override
  String get homePromoCountdownPrefix => 'Tugashiga qoldi';

  @override
  String get homeStoryDiscounts => 'Chegirmalar\n-70%';

  @override
  String get homeStoryRings => 'Uzuklar';

  @override
  String get homeStoryNew => 'Yyangiliklar';

  @override
  String get homeStoryEarrings => 'Sirg\'alar';

  @override
  String get homeStoryChains => 'Zanjirlar';

  @override
  String get homeStoryGifts => 'Sog\'liqlar';

  @override
  String get buyNow => 'Sotib olish';

  @override
  String get filterAll => 'Hammasi';

  @override
  String get filterGold => 'Oltin';

  @override
  String get filterSilver => 'Kumush';

  @override
  String get filterGiltSilver => 'Qoplama kumush';

  @override
  String get productAddedToCart => 'Mahsulot savatga qo\'shildi';

  @override
  String productWeightGrams(String weight) {
    return '$weight g';
  }

  @override
  String get homeCollectionsComingSoon => 'Tez orada yangi kolleksiyalar';

  @override
  String get exitAppDialogTitle => 'Ilovadan chiqilsinmi?';

  @override
  String get exitAppDialogMessage => 'Haqiqatan ham chiqmoqchimisiz?';

  @override
  String get exitAppConfirm => 'Ha';

  @override
  String get exitAppCancel => 'Yo\'q';

  @override
  String cartBonusLimitHint(String percent) {
    return 'Bonuslar bilan buyurtma summasining $percent% gacha to‘lash mumkin';
  }

  @override
  String homePromoSpotsRemaining(int remaining, int limit) {
    return 'Qolgan joylar: $limit tadan $remaining';
  }

  @override
  String get cartBonusDiscountLabel => 'Bonus chegirmasi';
}
