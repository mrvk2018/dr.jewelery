import 'l10n_format.dart';

export 'app_language.dart';

abstract final class CatalogUiStringKeys {
  static const activeFilters = 'cat_active_filters';
  static const reset = 'cat_reset';
  static const loadingCatalog = 'cat_loading';
  static const allItemsCount = 'cat_all_items_count';
  static const allItemsCountMore = 'cat_all_items_count_more';
  static const categorySummary = 'cat_category_summary';
  static const categorySummaryMore = 'cat_category_summary_more';
  static const loadedSuffix = 'cat_loaded_suffix';
  static const productsNotFound = 'cat_not_found';
  static const productsNotFoundHint = 'cat_not_found_hint';
  static const searchHint = 'cat_search_hint';
  static const filters = 'cat_filters';
  static const filtersTitle = 'cat_filters_title';
  static const search = 'cat_search';
  static const category = 'cat_category';
  static const metal = 'cat_metal';
  static const insert = 'cat_insert';
  static const assay = 'cat_assay';
  static const price = 'cat_price';
  static const weight = 'cat_weight';
  static const size = 'cat_size';
  static const sku = 'cat_sku';
  static const skuServerHint = 'cat_sku_server_hint';
  static const priceFrom = 'cat_price_from';
  static const priceTo = 'cat_price_to';
  static const anyPrice = 'cat_any_price';
  static const weightGrams = 'cat_weight_grams';
  static const apply = 'cat_apply';
  static const applyWithCount = 'cat_apply_count';
  static const showResults = 'cat_show_results';
  static const showResultsCount = 'cat_show_results_count';
  static const showroomFilter = 'cat_showroom_filter';
  static const additional = 'cat_additional';
  static const additionalCount = 'cat_additional_count';
  static const show = 'cat_show';
  static const loading = 'cat_loading_short';
  static const store = 'cat_store';
  static const storeAll = 'cat_store_all';
  static const storeIncheon = 'cat_store_icn';
  static const storeAnsan = 'cat_store_ans';
  static const slangPrefix = 'cat_slang_prefix';
  static const activeCount = 'cat_active_count';
  static const expand = 'cat_expand';
  static const collapse = 'cat_collapse';
  static const sort = 'cat_sort';
  static const ringSubtypeSection = 'cat_ring_subtype_section';
  static const earringSubtypeSection = 'cat_earring_subtype_section';
  static const sortPriceAsc = 'cat_sort_price_asc';
  static const sortPriceDesc = 'cat_sort_price_desc';
  static const sortDefault = 'cat_sort_default';
  static const viewAllProducts = 'cat_view_all_products';
}

const _catalogUiStrings = <String, Map<String, String>>{
  CatalogUiStringKeys.activeFilters: {
    'ru': 'Активных фильтров: {count}',
    'kk': 'Белсенді сүзгілер: {count}',
    'ko': '적용된 필터: {count}개',
    'en': 'Active filters: {count}',
    'uz': 'Faol filtrlar: {count}',
  },
  CatalogUiStringKeys.reset: {
    'ru': 'Сбросить',
    'kk': 'Тазалау',
    'ko': '초기화',
    'en': 'Reset',
    'uz': 'Tozalash',
  },
  CatalogUiStringKeys.loadingCatalog: {
    'ru': 'Загрузка каталога…',
    'kk': 'Каталог жүктелуде…',
    'ko': '카탈로그 불러오는 중…',
    'en': 'Loading catalog…',
    'uz': 'Katalog yuklanmoqda…',
  },
  CatalogUiStringKeys.allItemsCount: {
    'ru': 'Все изделия · {count}',
    'kk': 'Барлық бұйымдар · {count}',
    'ko': '전체 상품 · {count}',
    'en': 'All items · {count}',
    'uz': 'Barcha buyumlar · {count}',
  },
  CatalogUiStringKeys.allItemsCountMore: {
    'ru': 'Все изделия · {count}+',
    'kk': 'Барлық бұйымдар · {count}+',
    'ko': '전체 상품 · {count}+',
    'en': 'All items · {count}+',
    'uz': 'Barcha buyumlar · {count}+',
  },
  CatalogUiStringKeys.categorySummary: {
    'ru': '{labels} · {count}',
    'kk': '{labels} · {count}',
    'ko': '{labels} · {count}',
    'en': '{labels} · {count}',
    'uz': '{labels} · {count}',
  },
  CatalogUiStringKeys.categorySummaryMore: {
    'ru': '{labels} · {count}+',
    'kk': '{labels} · {count}+',
    'ko': '{labels} · {count}+',
    'en': '{labels} · {count}+',
    'uz': '{labels} · {count}+',
  },
  CatalogUiStringKeys.loadedSuffix: {
    'ru': ' (загружено)',
    'kk': ' (жүктелді)',
    'ko': ' (로드됨)',
    'en': ' (loaded)',
    'uz': ' (yuklandi)',
  },
  CatalogUiStringKeys.productsNotFound: {
    'ru': 'Товары не найдены',
    'kk': 'Тауарлар табылмады',
    'ko': '상품을 찾을 수 없습니다',
    'en': 'No products found',
    'uz': 'Mahsulot topilmadi',
  },
  CatalogUiStringKeys.productsNotFoundHint: {
    'ru': 'Измените параметры фильтрации или нажмите «Сбросить»',
    'kk': 'Сүзгі параметрлерін өзгертіңіз немесе «Тазалау» басыңыз',
    'ko': '필터를 조정하거나 초기화해 보세요',
    'en': 'Adjust filters or tap Reset',
    'uz': 'Filtrlarni o\'zgartiring yoki «Tozalash»ni bosing',
  },
  CatalogUiStringKeys.searchHint: {
    'ru': 'Поиск украшений',
    'kk': 'Әшектерді іздеу',
    'ko': '주얼리 검색',
    'en': 'Search jewelry',
    'uz': 'Zargarlik buyumlarini qidirish',
  },
  CatalogUiStringKeys.filters: {
    'ru': 'Фильтры',
    'kk': 'Сүзгілер',
    'ko': '필터',
    'en': 'Filters',
    'uz': 'Filtrlar',
  },
  CatalogUiStringKeys.filtersTitle: {
    'ru': 'Фильтры',
    'kk': 'Сүзгілер',
    'ko': '필터',
    'en': 'Filters',
    'uz': 'Filtrlar',
  },
  CatalogUiStringKeys.search: {
    'ru': 'Поиск',
    'kk': 'Іздеу',
    'ko': '검색',
    'en': 'Search',
    'uz': 'Qidiruv',
  },
  CatalogUiStringKeys.category: {
    'ru': 'Категория',
    'kk': 'Санат',
    'ko': '카테고리',
    'en': 'Category',
    'uz': 'Turkum',
  },
  CatalogUiStringKeys.metal: {
    'ru': 'Металл',
    'kk': 'Металл',
    'ko': '메탈',
    'en': 'Metal',
    'uz': 'Metall',
  },
  CatalogUiStringKeys.insert: {
    'ru': 'Вставка',
    'kk': 'Қондырма',
    'ko': '스톤',
    'en': 'Stone',
    'uz': 'Tosh',
  },
  CatalogUiStringKeys.assay: {
    'ru': 'Проба',
    'kk': 'Сына',
    'ko': '함량',
    'en': 'Purity',
    'uz': 'Proba',
  },
  CatalogUiStringKeys.price: {
    'ru': 'Цена (₩)',
    'kk': 'Баға (₩)',
    'ko': '가격 (₩)',
    'en': 'Price (₩)',
    'uz': 'Narx (₩)',
  },
  CatalogUiStringKeys.weight: {
    'ru': 'Вес (г)',
    'kk': 'Салмағы (г)',
    'ko': '중량 (g)',
    'en': 'Weight (g)',
    'uz': 'Og\'irligi (g)',
  },
  CatalogUiStringKeys.size: {
    'ru': 'Размер',
    'kk': 'Өлшемі',
    'ko': '사이즈',
    'en': 'Size',
    'uz': 'O\'lcham',
  },
  CatalogUiStringKeys.sku: {
    'ru': 'Артикул (SKU)',
    'kk': 'Артикул (SKU)',
    'ko': 'SKU',
    'en': 'SKU',
    'uz': 'Artikul (SKU)',
  },
  CatalogUiStringKeys.skuServerHint: {
    'ru': 'SKU (поиск на сервере)',
    'kk': 'SKU (серверде іздеу)',
    'ko': 'SKU (서버 검색)',
    'en': 'SKU (server search)',
    'uz': 'SKU (serverda qidiruv)',
  },
  CatalogUiStringKeys.priceFrom: {
    'ru': 'От (₩)',
    'kk': 'Бастап (₩)',
    'ko': '최저 (₩)',
    'en': 'From (₩)',
    'uz': 'Dan (₩)',
  },
  CatalogUiStringKeys.priceTo: {
    'ru': 'До (₩)',
    'kk': 'Дейін (₩)',
    'ko': '최고 (₩)',
    'en': 'To (₩)',
    'uz': 'Gacha (₩)',
  },
  CatalogUiStringKeys.anyPrice: {
    'ru': 'Любая',
    'kk': 'Кез келген',
    'ko': '제한 없음',
    'en': 'Any',
    'uz': 'Istalgan',
  },
  CatalogUiStringKeys.weightGrams: {
    'ru': '{weight} г',
    'kk': '{weight} г',
    'ko': '{weight}g',
    'en': '{weight} g',
    'uz': '{weight} g',
  },
  CatalogUiStringKeys.apply: {
    'ru': 'Применить',
    'kk': 'Қолдану',
    'ko': '적용',
    'en': 'Apply',
    'uz': 'Qo\'llash',
  },
  CatalogUiStringKeys.applyWithCount: {
    'ru': 'Применить ({count})',
    'kk': 'Қолдану ({count})',
    'ko': '적용 ({count})',
    'en': 'Apply ({count})',
    'uz': 'Qo\'llash ({count})',
  },
  CatalogUiStringKeys.showResults: {
    'ru': 'Показать результаты',
    'kk': 'Нәтижелерді көрсету',
    'ko': '결과 보기',
    'en': 'Show results',
    'uz': 'Natijalarni ko\'rsatish',
  },
  CatalogUiStringKeys.showResultsCount: {
    'ru': 'Показать результаты ({count})',
    'kk': 'Нәтижелерді көрсету ({count})',
    'ko': '결과 보기 ({count})',
    'en': 'Show results ({count})',
    'uz': 'Natijalarni ko\'rsatish ({count})',
  },
  CatalogUiStringKeys.showroomFilter: {
    'ru': 'Фильтр витрины',
    'kk': 'Витрина сүзгісі',
    'ko': '쇼핑 필터',
    'en': 'Showcase filter',
    'uz': 'Vitrina filtri',
  },
  CatalogUiStringKeys.additional: {
    'ru': 'Дополнительно',
    'kk': 'Қосымша',
    'ko': '추가 옵션',
    'en': 'More',
    'uz': 'Qo\'shimcha',
  },
  CatalogUiStringKeys.additionalCount: {
    'ru': 'Доп. ({count})',
    'kk': 'Қос. ({count})',
    'ko': '추가 ({count})',
    'en': 'More ({count})',
    'uz': 'Qo\'sh. ({count})',
  },
  CatalogUiStringKeys.show: {
    'ru': 'Показать',
    'kk': 'Көрсету',
    'ko': '보기',
    'en': 'Show',
    'uz': 'Ko\'rsatish',
  },
  CatalogUiStringKeys.loading: {
    'ru': 'Загрузка…',
    'kk': 'Жүктелуде…',
    'ko': '불러오는 중…',
    'en': 'Loading…',
    'uz': 'Yuklanmoqda…',
  },
  CatalogUiStringKeys.store: {
    'ru': 'Магазин',
    'kk': 'Дүкен',
    'ko': '매장',
    'en': 'Store',
    'uz': 'Do\'kon',
  },
  CatalogUiStringKeys.storeAll: {
    'ru': 'Все',
    'kk': 'Барлығы',
    'ko': '전체',
    'en': 'All',
    'uz': 'Hammasi',
  },
  CatalogUiStringKeys.storeIncheon: {
    'ru': 'Инчхон',
    'kk': 'Инчхон',
    'ko': '인천',
    'en': 'Incheon',
    'uz': 'Incheon',
  },
  CatalogUiStringKeys.storeAnsan: {
    'ru': 'Ансан',
    'kk': 'Ансан',
    'ko': '안산',
    'en': 'Ansan',
    'uz': 'Ansan',
  },
  CatalogUiStringKeys.slangPrefix: {
    'ru': 'Сленг: {tags}',
    'kk': 'Сленг: {tags}',
    'ko': '태그: {tags}',
    'en': 'Tags: {tags}',
    'uz': 'Teglar: {tags}',
  },
  CatalogUiStringKeys.activeCount: {
    'ru': 'активно: {count}',
    'kk': 'белсенді: {count}',
    'ko': '적용: {count}',
    'en': 'active: {count}',
    'uz': 'faol: {count}',
  },
  CatalogUiStringKeys.expand: {
    'ru': 'Развернуть',
    'kk': 'Жаю',
    'ko': '펼치기',
    'en': 'Expand',
    'uz': 'Yoyish',
  },
  CatalogUiStringKeys.collapse: {
    'ru': 'Свернуть',
    'kk': 'Жию',
    'ko': '접기',
    'en': 'Collapse',
    'uz': 'Yig\'ish',
  },
  CatalogUiStringKeys.sort: {
    'ru': 'Сортировка',
    'kk': 'Сұрыптау',
    'ko': '정렬',
    'en': 'Sort',
    'uz': 'Saralash',
  },
  CatalogUiStringKeys.ringSubtypeSection: {
    'ru': 'Вид кольца',
    'kk': 'Сақина түрі',
    'ko': '반지 유형',
    'en': 'Ring style',
    'uz': 'Uzuk turi',
  },
  CatalogUiStringKeys.earringSubtypeSection: {
    'ru': 'Вид серёг',
    'kk': 'Сырға түрі',
    'ko': '귀걸이 유형',
    'en': 'Earring style',
    'uz': 'Sirg\'a turi',
  },
  CatalogUiStringKeys.sortDefault: {
    'ru': 'По умолчанию',
    'kk': 'Әдепкі',
    'ko': '기본',
    'en': 'Default',
    'uz': 'Standart',
  },
  CatalogUiStringKeys.sortPriceAsc: {
    'ru': 'Сначала дешевле',
    'kk': 'Арзанырақ алдымен',
    'ko': '낮은 가격순',
    'en': 'Price: low to high',
    'uz': 'Avval arzonroq',
  },
  CatalogUiStringKeys.sortPriceDesc: {
    'ru': 'Сначала дороже',
    'kk': 'Қымбатты алдымен',
    'ko': '높은 가격순',
    'en': 'Price: high to low',
    'uz': 'Avval qimmatroq',
  },
  CatalogUiStringKeys.viewAllProducts: {
    'ru': 'Смотреть весь каталог',
    'kk': 'Толық каталогты көру',
    'ko': '전체 상품 보기',
    'en': 'View all products',
    'uz': 'Barcha mahsulotlar',
  },
};

String catalogUiTr(String key, String languageCode) {
  return _catalogUiStrings[key]?[languageCode] ??
      _catalogUiStrings[key]?['en'] ??
      key;
}

String catalogUiTrFormat(
  String key,
  String languageCode,
  Map<String, Object?> params,
) {
  return formatL10n(catalogUiTr(key, languageCode), params);
}