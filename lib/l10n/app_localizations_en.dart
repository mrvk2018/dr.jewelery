// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Dr. Jewelry';

  @override
  String get appTagline => 'Eternal elegance, crafted for you';

  @override
  String get home => 'Home';

  @override
  String get catalog => 'Catalog';

  @override
  String get cart => 'Cart';

  @override
  String get favorites => 'Favorites';

  @override
  String get favoritesEmptyTitle => 'No favorites yet';

  @override
  String get favoritesEmptySubtitle =>
      'Tap the heart on a jewelry card and it will appear here';

  @override
  String get profile => 'Profile';

  @override
  String get support => 'Support';

  @override
  String get addToCart => 'Add to cart';

  @override
  String get outOfStock => 'Out of stock';

  @override
  String get continueOnboarding => 'Continue';

  @override
  String get translateAllLanguages => 'Translate to all languages (AI)';

  @override
  String get translating => 'Translating...';

  @override
  String get translationDone =>
      'Translations filled — review and edit if needed';

  @override
  String get productNameRu => 'Name (RU)';

  @override
  String get productDescriptionRu => 'Description (RU)';

  @override
  String get translationsTitle => 'Translations (KO / EN / UZ / KK)';

  @override
  String get languageKo => '한국어 (KO)';

  @override
  String get languageEn => 'English (EN)';

  @override
  String get languageUz => 'O\'zbekcha (UZ)';

  @override
  String get languageKk => 'Қазақша (KK)';

  @override
  String get homeRecommendedTitle => 'Recommended for you';

  @override
  String get homePromoTitle => 'GRAND\nSALE';

  @override
  String get homePromoSubtitle => 'Exclusive jewelry at special prices';

  @override
  String get homePromoBadge => 'LIMITED OFFER';

  @override
  String get homePromoCountdownPrefix => 'Time remaining';

  @override
  String get homeStoryDiscounts => 'Discounts\n-70%';

  @override
  String get homeStoryRings => 'Rings';

  @override
  String get homeStoryNew => 'New In';

  @override
  String get homeStoryEarrings => 'Earrings';

  @override
  String get homeStoryChains => 'Chains';

  @override
  String get homeStoryGifts => 'Gifts';

  @override
  String get buyNow => 'Buy Now';

  @override
  String get filterAll => 'All';

  @override
  String get filterGold => 'Gold';

  @override
  String get filterSilver => 'Silver';

  @override
  String get filterGiltSilver => 'Gilt silver';

  @override
  String get productAddedToCart => 'Added to cart';

  @override
  String productWeightGrams(String weight) {
    return '$weight g';
  }

  @override
  String get homeCollectionsComingSoon => 'New collections coming soon';

  @override
  String get exitAppDialogTitle => 'Exit the app?';

  @override
  String get exitAppDialogMessage => 'Are you sure you want to exit?';

  @override
  String get exitAppConfirm => 'Yes';

  @override
  String get exitAppCancel => 'No';

  @override
  String cartBonusLimitHint(String percent) {
    return 'Bonuses can cover up to $percent% of the product total';
  }

  @override
  String homePromoSpotsRemaining(int remaining, int limit) {
    return 'Spots left: $remaining of $limit';
  }

  @override
  String get cartBonusDiscountLabel => 'Bonus discount';
}
