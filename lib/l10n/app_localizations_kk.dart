// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Kazakh (`kk`).
class AppLocalizationsKk extends AppLocalizations {
  AppLocalizationsKk([String locale = 'kk']) : super(locale);

  @override
  String get appTitle => 'Dr. Jewelry';

  @override
  String get appTagline => 'Сіз үшін жасалған мәңгілік талғампаздық';

  @override
  String get home => 'Басты бет';

  @override
  String get catalog => 'Каталог';

  @override
  String get cart => 'Себет';

  @override
  String get favorites => 'Таңдаулылар';

  @override
  String get favoritesEmptyTitle => 'Таңдаулылар әлі жоқ';

  @override
  String get favoritesEmptySubtitle =>
      'Әшекей карточкасындағы жүректі басыңыз — ол осында пайда болады';

  @override
  String get profile => 'Профиль';

  @override
  String get support => 'Қолдау';

  @override
  String get addToCart => 'Себетке салу';

  @override
  String get outOfStock => 'Қолда жоқ';

  @override
  String get continueOnboarding => 'Жалғастыру';

  @override
  String get translateAllLanguages => 'Барлық тілдерге аудару (AI)';

  @override
  String get translating => 'Аударылуда...';

  @override
  String get translationDone =>
      'Аудармалар толтырылды — тексеріп, қажет болса өңдеңіз';

  @override
  String get productNameRu => 'Атауы (RU)';

  @override
  String get productDescriptionRu => 'Сипаттамасы (RU)';

  @override
  String get translationsTitle => 'Аудармалар (KO / EN / UZ / KK)';

  @override
  String get languageKo => '한국어 (KO)';

  @override
  String get languageEn => 'English (EN)';

  @override
  String get languageUz => 'O\'zbekcha (UZ)';

  @override
  String get languageKk => 'Қазақша (KK)';

  @override
  String get homeRecommendedTitle => 'Сізге ұсынамыз';

  @override
  String get homePromoTitle => 'ҮЛКЕН\nЖЕҢІЛДІКТЕР';

  @override
  String get homePromoSubtitle => 'Ерекше бағамен эксклюзивті әшекейлер';

  @override
  String get homePromoBadge => 'ШЕКТЕУЛІҰСЫНЫС';

  @override
  String get homePromoCountdownPrefix => 'Аяқталуына қалды';

  @override
  String get homeStoryDiscounts => 'Жеңілдіктер\n-70%';

  @override
  String get homeStoryRings => 'Жүзіктер';

  @override
  String get homeStoryNew => 'Жаңалықтар';

  @override
  String get homeStoryEarrings => 'Сырғалар';

  @override
  String get homeStoryChains => 'Шынжырлар';

  @override
  String get homeStoryGifts => 'Сыйлықтар';

  @override
  String get buyNow => 'Сатып алу';

  @override
  String get filterAll => 'Барлығы';

  @override
  String get filterGold => 'Алтын';

  @override
  String get filterSilver => 'Күміс';

  @override
  String get filterGiltSilver => 'Сусынды күміс';

  @override
  String get productAddedToCart => 'Тауар себетке қосылды';

  @override
  String productWeightGrams(String weight) {
    return '$weight г';
  }

  @override
  String get homeCollectionsComingSoon => 'Жаңа коллекциялар жақында';

  @override
  String get exitAppDialogTitle => 'Қосымшadan шығу керек пе?';

  @override
  String get exitAppDialogMessage => 'Шынымен шығыңыз келе ме?';

  @override
  String get exitAppConfirm => 'Иә';

  @override
  String get exitAppCancel => 'Жоқ';

  @override
  String cartBonusLimitHint(String percent) {
    return 'Бонустармен тапсырыс сомасының $percent%-ға дейін төлеуге болады';
  }

  @override
  String homePromoSpotsRemaining(int remaining, int limit) {
    return 'Орын қалды: $limit ішінен $remaining';
  }

  @override
  String get cartBonusDiscountLabel => 'Бонус жеңілдігі';
}
