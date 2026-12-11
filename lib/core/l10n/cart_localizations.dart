import 'l10n_format.dart';

export 'app_language.dart';

abstract final class CartStringKeys {
  static const clear = 'cart_clear';
  static const itemsHeading = 'cart_items_heading';
  static const emptyTitle = 'cart_empty_title';
  static const emptySubtitle = 'cart_empty_subtitle';
  static const goToCatalog = 'cart_go_to_catalog';
  static const sizeLabel = 'cart_size_label';
  static const unavailable = 'cart_unavailable';
  static const loyalty = 'cart_loyalty';
  static const promoHint = 'cart_promo_hint';
  static const spendBonuses = 'cart_spend_bonuses';
  static const availableBonuses = 'cart_available_bonuses';
  static const subtotal = 'cart_subtotal';
  static const discount = 'cart_discount';
  static const promoCode = 'cart_promo_code';
  static const bonusesSpent = 'cart_bonuses_spent';
  static const totalToPay = 'cart_total_to_pay';
  static const proceedCheckout = 'cart_proceed_checkout';
  static const promoNotFound = 'cart_promo_not_found';
  static const promoLookupFailed = 'cart_promo_lookup_failed';
  static const promoBuiltinApplied = 'cart_promo_builtin_applied';
  static const promoSellerApplied = 'cart_promo_seller_applied';
  static const promoAlreadyLinked = 'cart_promo_already_linked';
  static const cashbackEarn = 'cart_cashback_earn';
}

const _cartStrings = <String, Map<String, String>>{
  CartStringKeys.clear: {
    'ru': 'Очистить',
    'kk': 'Тазалау',
    'ko': '비우기',
    'en': 'Clear',
    'uz': 'Tozalash',
  },
  CartStringKeys.itemsHeading: {
    'ru': 'Товары ({count})',
    'kk': 'Тауарлар ({count})',
    'ko': '상품 ({count})',
    'en': 'Items ({count})',
    'uz': 'Mahsulotlar ({count})',
  },
  CartStringKeys.emptyTitle: {
    'ru': 'Корзина пуста',
    'kk': 'Себет бос',
    'ko': '장바구니가 비어 있습니다',
    'en': 'Your cart is empty',
    'uz': 'Savatcha bo\'sh',
  },
  CartStringKeys.emptySubtitle: {
    'ru': 'Добавьте украшения из каталога или главной страницы',
    'kk': 'Каталогтан немесе басты беттен әшектерді қосыңыз',
    'ko': '카탈로그나 홈에서 주얼리를 담아 보세요',
    'en': 'Add jewelry from the catalog or home page',
    'uz': 'Katalog yoki bosh sahifadan buyum qo\'shing',
  },
  CartStringKeys.goToCatalog: {
    'ru': 'Перейти в каталог',
    'kk': 'Каталогқа өту',
    'ko': '카탈로그 보기',
    'en': 'Browse catalog',
    'uz': 'Katalogga o\'tish',
  },
  CartStringKeys.sizeLabel: {
    'ru': 'Размер: {size}',
    'kk': 'Өлшемі: {size}',
    'ko': '사이즈: {size}',
    'en': 'Size: {size}',
    'uz': 'O\'lcham: {size}',
  },
  CartStringKeys.unavailable: {
    'ru': 'Недоступен для заказа',
    'kk': 'Тапсырысқа жарамсыз',
    'ko': '주문할 수 없습니다',
    'en': 'Unavailable for order',
    'uz': 'Buyurtma uchun mavjud emas',
  },
  CartStringKeys.loyalty: {
    'ru': 'Лояльность',
    'kk': 'Адалдық бағдарламасы',
    'ko': '보너스·혜택',
    'en': 'Loyalty',
    'uz': 'Sodiqlik',
  },
  CartStringKeys.promoHint: {
    'ru': 'Промокод',
    'kk': 'Промокод',
    'ko': '프로모션 코드',
    'en': 'Promo code',
    'uz': 'Promokod',
  },
  CartStringKeys.spendBonuses: {
    'ru': 'Списать бонусы (₩)',
    'kk': 'Бонусты есептен шығару (₩)',
    'ko': '보너스 사용 (₩)',
    'en': 'Use bonus points (₩)',
    'uz': 'Bonuslarni yozish (₩)',
  },
  CartStringKeys.availableBonuses: {
    'ru': 'Доступно: {amount}',
    'kk': 'Қолжетімді: {amount}',
    'ko': '사용 가능: {amount}',
    'en': 'Available: {amount}',
    'uz': 'Mavjud: {amount}',
  },
  CartStringKeys.subtotal: {
    'ru': 'Стоимость',
    'kk': 'Құны',
    'ko': '상품 금액',
    'en': 'Subtotal',
    'uz': 'Narxi',
  },
  CartStringKeys.discount: {
    'ru': 'Скидка',
    'kk': 'Жеңілдік',
    'ko': '할인',
    'en': 'Discount',
    'uz': 'Chegirma',
  },
  CartStringKeys.promoCode: {
    'ru': 'Промокод',
    'kk': 'Промокод',
    'ko': '프로모션 코드',
    'en': 'Promo code',
    'uz': 'Promokod',
  },
  CartStringKeys.bonusesSpent: {
    'ru': 'Списано бонусов',
    'kk': 'Есептен шығарылған бонустар',
    'ko': '사용한 보너스',
    'en': 'Bonus used',
    'uz': 'Yechilgan bonuslar',
  },
  CartStringKeys.totalToPay: {
    'ru': 'Итого к оплате',
    'kk': 'Төлемге барлығы',
    'ko': '결제 예정 금액',
    'en': 'Total due',
    'uz': 'Jami to\'lov',
  },
  CartStringKeys.proceedCheckout: {
    'ru': 'Перейти к оплате',
    'kk': 'Төлемге өту',
    'ko': '결제하기',
    'en': 'Proceed to checkout',
    'uz': 'To\'lovga o\'tish',
  },
  CartStringKeys.promoNotFound: {
    'ru': 'Промокод не найден',
    'kk': 'Промокод табылмады',
    'ko': '프로모 코드를 찾을 수 없습니다',
    'en': 'Promo code not found',
    'uz': 'Promokod topilmadi',
  },
  CartStringKeys.promoLookupFailed: {
    'ru': 'Не удалось проверить промокод',
    'kk': 'Промокодты тексеру мүмкін болмады',
    'ko': '프로모 코드를 확인하지 못했습니다',
    'en': 'Could not verify the promo code',
    'uz': 'Promokodni tekshirib bo\'lmadi',
  },
  CartStringKeys.promoBuiltinApplied: {
    'ru': 'Скидка 5% применена',
    'kk': '5% жеңілдік қолданылды',
    'ko': '5% 할인이 적용되었습니다',
    'en': '5% discount applied',
    'uz': '5% chegirma qo\'llanildi',
  },
  CartStringKeys.promoSellerApplied: {
    'ru': '{name} ({code}): золото {gold}%, серебро {silver}%',
    'kk': '{name} ({code}): алтын {gold}%, күміс {silver}%',
    'ko': '{name} ({code}): 금 {gold}%, 은 {silver}%',
    'en': '{name} ({code}): gold {gold}%, silver {silver}%',
    'uz': '{name} ({code}): oltin {gold}%, kumush {silver}%',
  },
  CartStringKeys.promoAlreadyLinked: {
    'ru': 'Аккаунт уже привязан к другому продавцу',
    'kk': 'Аккаунт басқа сатушыға байланған',
    'ko': '계정이 다른 판매자에 연결되어 있습니다',
    'en': 'This account is already linked to another seller',
    'uz': 'Hisob boshqa sotuvchiga bog\'langan',
  },
  CartStringKeys.cashbackEarn: {
    'ru': 'Начислим бонусов за заказ',
    'kk': 'Тапсырыс үшін бонус',
    'ko': '주문 보너스 적립',
    'en': 'Bonus earned on this order',
    'uz': 'Buyurtma uchun bonus',
  },
};

String cartTr(String key, String languageCode) {
  return _cartStrings[key]?[languageCode] ??
      _cartStrings[key]?['en'] ??
      key;
}

String cartTrFormat(
  String key,
  String languageCode,
  Map<String, Object?> params,
) {
  return formatL10n(cartTr(key, languageCode), params);
}