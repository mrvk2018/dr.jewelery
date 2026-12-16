/// Рекламный баннер витрины (`public.promo_banners`).
class PromoBannerItem {
  const PromoBannerItem({
    this.id,
    required this.sortOrder,
    required this.isActive,
    required this.bannerKind,
    required this.badgeRu,
    required this.badgeKo,
    required this.badgeEn,
    required this.badgeKk,
    required this.badgeUz,
    required this.titleRu,
    required this.titleKo,
    required this.titleEn,
    required this.titleKk,
    required this.titleUz,
    required this.subtitleRu,
    required this.subtitleKo,
    required this.subtitleEn,
    required this.subtitleKk,
    required this.subtitleUz,
    required this.finePrintRu,
    required this.finePrintKo,
    required this.finePrintEn,
    required this.finePrintKk,
    required this.finePrintUz,
  });

  final String? id;
  final int sortOrder;
  final bool isActive;
  final String bannerKind;

  final String badgeRu;
  final String badgeKo;
  final String badgeEn;
  final String badgeKk;
  final String badgeUz;

  final String titleRu;
  final String titleKo;
  final String titleEn;
  final String titleKk;
  final String titleUz;

  final String subtitleRu;
  final String subtitleKo;
  final String subtitleEn;
  final String subtitleKk;
  final String subtitleUz;

  final String finePrintRu;
  final String finePrintKo;
  final String finePrintEn;
  final String finePrintKk;
  final String finePrintUz;

  static const kinds = ['countdown', 'first_50_promo', 'custom'];

  factory PromoBannerItem.fromRow(Map<String, dynamic> row) {
    return PromoBannerItem(
      id: row['id']?.toString(),
      sortOrder: (row['sort_order'] as num?)?.toInt() ?? 0,
      isActive: row['is_active'] as bool? ?? true,
      bannerKind: row['banner_kind']?.toString() ?? 'custom',
      badgeRu: row['badge_ru']?.toString() ?? '',
      badgeKo: row['badge_ko']?.toString() ?? '',
      badgeEn: row['badge_en']?.toString() ?? '',
      badgeKk: row['badge_kk']?.toString() ?? '',
      badgeUz: row['badge_uz']?.toString() ?? '',
      titleRu: row['title_ru']?.toString() ?? '',
      titleKo: row['title_ko']?.toString() ?? '',
      titleEn: row['title_en']?.toString() ?? '',
      titleKk: row['title_kk']?.toString() ?? '',
      titleUz: row['title_uz']?.toString() ?? '',
      subtitleRu: row['subtitle_ru']?.toString() ?? '',
      subtitleKo: row['subtitle_ko']?.toString() ?? '',
      subtitleEn: row['subtitle_en']?.toString() ?? '',
      subtitleKk: row['subtitle_kk']?.toString() ?? '',
      subtitleUz: row['subtitle_uz']?.toString() ?? '',
      finePrintRu: row['fine_print_ru']?.toString() ?? '',
      finePrintKo: row['fine_print_ko']?.toString() ?? '',
      finePrintEn: row['fine_print_en']?.toString() ?? '',
      finePrintKk: row['fine_print_kk']?.toString() ?? '',
      finePrintUz: row['fine_print_uz']?.toString() ?? '',
    );
  }

  String badgeFor(String languageCode) =>
      _pickLocalized(languageCode, badgeRu, badgeKo, badgeEn, badgeKk, badgeUz);

  String titleFor(String languageCode) =>
      _pickLocalized(languageCode, titleRu, titleKo, titleEn, titleKk, titleUz);

  String subtitleFor(String languageCode) => _pickLocalized(
        languageCode,
        subtitleRu,
        subtitleKo,
        subtitleEn,
        subtitleKk,
        subtitleUz,
      );

  String finePrintFor(String languageCode) => _pickLocalized(
        languageCode,
        finePrintRu,
        finePrintKo,
        finePrintEn,
        finePrintKk,
        finePrintUz,
      );

  static String _pickLocalized(
    String languageCode,
    String ru,
    String ko,
    String en,
    String kk,
    String uz,
  ) {
    final lang = languageCode.split('-').first.toLowerCase();
    final primary = switch (lang) {
      'ko' => ko,
      'en' => en,
      'kk' => kk,
      'uz' => uz,
      _ => ru,
    };
    if (primary.trim().isNotEmpty) return primary;
    if (ru.trim().isNotEmpty) return ru;
    if (en.trim().isNotEmpty) return en;
    return ko;
  }

  static List<PromoBannerItem> get storefrontFallback => const [
        PromoBannerItem(
          sortOrder: 1,
          isActive: true,
          bannerKind: 'countdown',
          badgeRu: 'LIMITED OFFER',
          badgeKo: '한정 수량',
          badgeEn: 'LIMITED OFFER',
          badgeKk: 'ШЕКТЕУЛІ ҰСЫНЫС',
          badgeUz: 'CHEKLANGAN TAKLIF',
          titleRu: 'ГРАНДИОЗНАЯ\nРАСПРОДАЖА',
          titleKo: '역대급\n메가 세일',
          titleEn: 'GRAND\nSALE',
          titleKk: 'ҮЛКЕН\nЖЕҢІЛДІКТЕР',
          titleUz: 'ULKAN\nCHEGIRMALAR',
          subtitleRu: 'Эксклюзивные украшения по особым ценам',
          subtitleKo: '특별한 가격의 단독 주얼리 컬렉션',
          subtitleEn: 'Exclusive jewelry at special prices',
          subtitleKk: 'Ерекше бағамен эксклюзивті әшекейлер',
          subtitleUz: 'Maxsus narxlardagi eksklyuziv taqinchoqlar',
          finePrintRu: '',
          finePrintKo: '',
          finePrintEn: '',
          finePrintKk: '',
          finePrintUz: '',
        ),
        PromoBannerItem(
          sortOrder: 2,
          isActive: true,
          bannerKind: 'first_50_promo',
          badgeRu: 'АКЦИЯ • 50 МЕСТ',
          badgeKo: '한정 이벤트 • 50명',
          badgeEn: 'LIMITED • 50 SPOTS',
          badgeKk: 'АКЦИЯ • 50 ОРЫН',
          badgeUz: "AKSIYA • 50 O'RIN",
          titleRu: '50 000 ₩ БОНУСОВ\nПЕРВЫМ 50 ПОДПИСЧИКАМ',
          titleKo: '50,000₩ 보너스\n첫 50명에게',
          titleEn: '50,000 ₩ BONUS\nFOR THE FIRST 50 MEMBERS',
          titleKk: '50 000 ₩ БОНУС\nАЛҒАШҚЫ 50 ЖАЗЫЛУШЫҒА',
          titleUz: '50 000 ₩ BONUS\nBIRINCHI 50 OBUNACHIGA',
          subtitleRu: 'Дарим 50 000 бонусов на покупки в Dr. Jewelry',
          subtitleKo: 'Dr. Jewelry에서 쇼핑에 쓸 50,000 보너스를 드립니다',
          subtitleEn: 'Get 50,000 bonus points for shopping at Dr. Jewelry',
          subtitleKk: 'Dr. Jewelry-де сатып алуға 50 000 бонус сыйлаймыз',
          subtitleUz: 'Dr. Jewelry-da xaridlar uchun 50 000 bonus beramiz',
          finePrintRu:
              'Акция ограничена (только для первых 50 участников). Условие: зарегистрироваться в приложении или совершить покупку.',
          finePrintKo:
              '이벤트는 선착순 50명으로 제한됩니다. 조건: 앱에 가입하거나 구매를 완료하세요.',
          finePrintEn:
              'Promotion is limited to the first 50 participants. Requirement: register in the app or complete a purchase.',
          finePrintKk:
              'Акция шектеулі (тек алғашқы 50 қатысушыға). Шарт: қосымшаға тіркелу немесе сатып алу жасау.',
          finePrintUz:
              "Aksiya cheklangan (faqat birinchi 50 ishtirokchi uchun). Shart: ilovada ro'yxatdan o'tish yoki xarid qilish.",
        ),
      ];
}