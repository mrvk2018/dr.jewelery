// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Korean (`ko`).
class AppLocalizationsKo extends AppLocalizations {
  AppLocalizationsKo([String locale = 'ko']) : super(locale);

  @override
  String get appTitle => 'Dr. Jewelry';

  @override
  String get appTagline => '당신만을 위한 영원한 우아함';

  @override
  String get home => '홈';

  @override
  String get catalog => '카탈로그';

  @override
  String get cart => '장바구니';

  @override
  String get favorites => '찜';

  @override
  String get favoritesEmptyTitle => '찜한 상품이 없습니다';

  @override
  String get favoritesEmptySubtitle => '상품 카드의 하트를 누르면 여기에 표시됩니다';

  @override
  String get profile => '프로필';

  @override
  String get support => '고객센터';

  @override
  String get addToCart => '장바구니 담기';

  @override
  String get outOfStock => '품절';

  @override
  String get continueOnboarding => '계속';

  @override
  String get translateAllLanguages => '모든 언어로 번역 (AI)';

  @override
  String get translating => '번역 중...';

  @override
  String get translationDone => '번역이 완료되었습니다 — 확인 후 수정하세요';

  @override
  String get productNameRu => '이름 (RU)';

  @override
  String get productDescriptionRu => '설명 (RU)';

  @override
  String get translationsTitle => '번역 (KO / EN / UZ / KK)';

  @override
  String get languageKo => '한국어 (KO)';

  @override
  String get languageEn => 'English (EN)';

  @override
  String get languageUz => 'O\'zbekcha (UZ)';

  @override
  String get languageKk => 'Қазақша (KK)';

  @override
  String get homeRecommendedTitle => '추천 상품';

  @override
  String get homePromoTitle => '역대급\n메가 세일';

  @override
  String get homePromoSubtitle => '특별한 가격의 단독 주얼리 컬렉션';

  @override
  String get homePromoBadge => '한정 수량';

  @override
  String get homePromoCountdownPrefix => '마감까지 남은 시간';

  @override
  String get homeStoryDiscounts => '70%\n특가 세일';

  @override
  String get homeStoryRings => '반지';

  @override
  String get homeStoryNew => '신상품';

  @override
  String get homeStoryEarrings => '귀걸이';

  @override
  String get homeStoryChains => '체인 목걸이';

  @override
  String get homeStoryGifts => '선물 추천';

  @override
  String get buyNow => '바로 구매';

  @override
  String get filterAll => '전체';

  @override
  String get filterGold => '골드';

  @override
  String get filterSilver => '실버';

  @override
  String get filterGiltSilver => '도금 실버';

  @override
  String get productAddedToCart => '장바구니에 담았습니다';

  @override
  String productWeightGrams(String weight) {
    return '${weight}g';
  }

  @override
  String get homeCollectionsComingSoon => '새로운 컬렉션이 곧 공개됩니다';

  @override
  String get exitAppDialogTitle => '앱을 종료하시겠습니까?';

  @override
  String get exitAppDialogMessage => '정말 종료하시겠습니까?';

  @override
  String get exitAppConfirm => '예';

  @override
  String get exitAppCancel => '아니요';

  @override
  String cartBonusLimitHint(String percent) {
    return '보너스로 상품 금액의 최대 $percent%까지 결제할 수 있습니다';
  }

  @override
  String homePromoSpotsRemaining(int remaining, int limit) {
    return '남은 자리: $limit명 중 $remaining';
  }

  @override
  String get cartBonusDiscountLabel => '보너스 할인';
}
