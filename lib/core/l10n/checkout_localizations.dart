import '../utils/won_format.dart';
import 'l10n_format.dart';

export '../utils/won_format.dart';

export 'app_language.dart';

/// Ключи строк экрана оформления заказа.
abstract final class CheckoutStringKeys {
  static const title = 'checkout_title';
  static const deliveryAddress = 'delivery_address';
  static const postalCode = 'postal_code';
  static const postalCodeHint = 'postal_code_hint';
  static const search = 'search';
  static const roadAddress = 'road_address';
  static const roadAddressHint = 'road_address_hint';
  static const detailAddress = 'detail_address';
  static const detailAddressHint = 'detail_address_hint';
  static const recipient = 'recipient';
  static const recipientName = 'recipient_name';
  static const recipientNameHint = 'recipient_name_hint';
  static const phone = 'phone';
  static const phoneHint = 'phone_hint';
  static const deliveryMethod = 'delivery_method';
  static const courierTitle = 'courier_title';
  static const courierSubtitle = 'courier_subtitle';
  static const pickupTitle = 'pickup_title';
  static const pickupSubtitle = 'pickup_subtitle';
  static const free = 'free';
  static const orderSummary = 'order_summary';
  static const productsTotal = 'products_total';
  static const deliveryFee = 'delivery_fee';
  static const placeOrder = 'place_order';
  static const checkoutTermsCheckbox = 'checkout_terms_checkbox';
  static const checkoutTermsRequired = 'checkout_terms_required';
  static const errorPostalCode = 'error_postal_code';
  static const errorRoadAddress = 'error_road_address';
  static const errorDetailAddress = 'error_detail_address';
  static const errorRecipientName = 'error_recipient_name';
  static const errorPhone = 'error_phone';
  static const orderPlaced = 'order_placed';
  static const sellerPromoTitle = 'seller_promo_title';
  static const sellerPromoHint = 'seller_promo_hint';
  static const apply = 'checkout_apply';
  static const promoLabel = 'checkout_promo_label';
  static const bonusSpendLabel = 'checkout_bonus_spend_label';
  static const cashbackEarn = 'checkout_cashback_earn';
  static const referralDiscountLabel = 'checkout_referral_discount_label';
  static const payableProducts = 'checkout_payable_products';
  static const daumFallbackHint = 'checkout_daum_fallback_hint';
  static const bonusLimitError = 'checkout_bonus_limit_error';
  static const sellerPromoSignIn = 'seller_promo_sign_in';
  static const sellerPromoEmpty = 'seller_promo_empty';
  static const sellerPromoAuthRequired = 'seller_promo_auth_required';
  static const sellerPromoInvalid = 'seller_promo_invalid';
  static const sellerPromoFailed = 'seller_promo_failed';
  static const sellerPromoAlreadyLinked = 'seller_promo_already_linked';
  static const sellerPromoApplied = 'seller_promo_applied';
  static const sellerPromoLinked = 'seller_promo_linked';
  static const checkoutItemUnavailable = 'checkout_item_unavailable';
  static const daumLoadFailed = 'daum_load_failed';
  static const daumServiceUnavailable = 'daum_service_unavailable';
}

const checkoutLocalizations = <String, Map<String, String>>{
  CheckoutStringKeys.title: {
    'ru': 'Оформление заказа',
    'kk': 'Тапсырысты рәсімдеу',
    'ko': '주문하기',
    'en': 'Checkout',
    'uz': 'Buyurtmani rasmiylashtirish',
  },
  CheckoutStringKeys.deliveryAddress: {
    'ru': 'Адрес доставки',
    'kk': 'Жеткізу мекенжайы',
    'ko': '배송 주소',
    'en': 'Delivery Address',
    'uz': 'Yetkazib berish manzili',
  },
  CheckoutStringKeys.postalCode: {
    'ru': 'Почтовый индекс',
    'kk': 'Пошта индексі',
    'ko': '우편번호',
    'en': 'Postal Code',
    'uz': 'Pochta indeksi',
  },
  CheckoutStringKeys.postalCodeHint: {
    'ru': '5 цифр',
    'kk': '5 цифр',
    'ko': '5자리',
    'en': '5 digits',
    'uz': '5 raqam',
  },
  CheckoutStringKeys.search: {
    'ru': 'Поиск',
    'kk': 'Іздеу',
    'ko': '검색',
    'en': 'Search',
    'uz': 'Qidirish',
  },
  CheckoutStringKeys.roadAddress: {
    'ru': 'Основной адрес',
    'kk': 'Негізгі мекенжай',
    'ko': '도로명주소',
    'en': 'Road Address',
    'uz': 'Asosiy manzil',
  },
  CheckoutStringKeys.roadAddressHint: {
    'ru': 'Заполняется автоматически',
    'kk': 'Автоматты түрде толтырылады',
    'ko': '자동으로 입력됩니다',
    'en': 'Filled automatically',
    'uz': 'Avtomatik to\'ldiriladi',
  },
  CheckoutStringKeys.detailAddress: {
    'ru': 'Детальный адрес',
    'kk': 'Толық мекенжай',
    'ko': '상세주소',
    'en': 'Detailed Address',
    'uz': 'Batafsil manzil',
  },
  CheckoutStringKeys.detailAddressHint: {
    'ru': '101동 502호',
    'kk': '101-ғимарат 502-пәтер',
    'ko': '101동 502호',
    'en': 'Apt 502, Bldg 101',
    'uz': '101-dom 502-xona',
  },
  CheckoutStringKeys.recipient: {
    'ru': 'Данные получателя',
    'kk': 'Алушы деректері',
    'ko': '수령인 정보',
    'en': 'Recipient Details',
    'uz': 'Qabul qiluvchi ma\'lumotlari',
  },
  CheckoutStringKeys.recipientName: {
    'ru': 'Имя (ФИО)',
    'kk': 'Аты-жөні',
    'ko': '이름',
    'en': 'Full Name',
    'uz': 'F.I.O.',
  },
  CheckoutStringKeys.recipientNameHint: {
    'ru': 'Kim Min-jun',
    'kk': 'Kim Min-jun',
    'ko': '김민준',
    'en': 'Kim Min-jun',
    'uz': 'Kim Min-jun',
  },
  CheckoutStringKeys.phone: {
    'ru': 'Номер телефона',
    'kk': 'Телефон нөмірі',
    'ko': '휴대폰 번호',
    'en': 'Phone Number',
    'uz': 'Telefon raqami',
  },
  CheckoutStringKeys.phoneHint: {
    'ru': '010-0000-0000',
    'kk': '010-0000-0000',
    'ko': '010-0000-0000',
    'en': '010-0000-0000',
    'uz': '010-0000-0000',
  },
  CheckoutStringKeys.deliveryMethod: {
    'ru': 'Способ доставки',
    'kk': 'Жеткізу тәсілі',
    'ko': '배송 방법',
    'en': 'Delivery Method',
    'uz': 'Yetkazib berish usuli',
  },
  CheckoutStringKeys.courierTitle: {
    'ru': 'Стандартная доставка',
    'kk': 'Стандартты жеткізу',
    'ko': '택배',
    'en': 'Standard Delivery',
    'uz': 'Standart yetkazib berish',
  },
  CheckoutStringKeys.courierSubtitle: {
    'ru': 'Курьерская служба · 1–3 рабочих дня',
    'kk': 'Курьерлік қызмет · 1–3 жұмыс күні',
    'ko': '택배 · 1–3 영업일',
    'en': 'Courier · 1–3 business days',
    'uz': 'Kuryer · 1–3 ish kuni',
  },
  CheckoutStringKeys.pickupTitle: {
    'ru': 'Самовывоз из магазина',
    'kk': 'Дүкеннен алу',
    'ko': '방문수령',
    'en': 'Store Pickup',
    'uz': 'Do\'kondan olib ketish',
  },
  CheckoutStringKeys.pickupSubtitle: {
    'ru': 'Инчхон / Ансан · Dr. Jewelry',
    'kk': 'Инчхон / Ансан · Dr. Jewelry',
    'ko': '인천 / 안산 · Dr. Jewelry',
    'en': 'Incheon / Ansan · Dr. Jewelry',
    'uz': 'Inchxon / Ansan · Dr. Jewelry',
  },
  CheckoutStringKeys.free: {
    'ru': 'Бесплатно',
    'kk': 'Тегін',
    'ko': '무료',
    'en': 'Free',
    'uz': 'Bepul',
  },
  CheckoutStringKeys.orderSummary: {
    'ru': 'Итого',
    'kk': 'Жиыны',
    'ko': '합계',
    'en': 'Summary',
    'uz': 'Jami',
  },
  CheckoutStringKeys.productsTotal: {
    'ru': 'Товары',
    'kk': 'Тауарлар',
    'ko': '상품',
    'en': 'Products',
    'uz': 'Mahsulotlar',
  },
  CheckoutStringKeys.deliveryFee: {
    'ru': 'Доставка',
    'kk': 'Жеткізу',
    'ko': '배송비',
    'en': 'Delivery',
    'uz': 'Yetkazib berish',
  },
  CheckoutStringKeys.placeOrder: {
    'ru': 'Оформить заказ',
    'kk': 'Тапсырыс беру',
    'ko': '주문하기',
    'en': 'Place Order',
    'uz': 'Buyurtma berish',
  },
  CheckoutStringKeys.checkoutTermsCheckbox: {
    'ru':
        '[Обязательно] Согласен с заказом, условиями использования и политикой '
        'конфиденциальности',
    'kk':
        '[Міндетті] Тапсырыс, пайдалану шарттары және құпиялылық саясатына '
        'келісемін',
    'ko': '[필수] 주문 내용 및 이용약관·개인정보 처리방침에 동의합니다',
    'en':
        '[Required] I agree to the order details, terms of use, and privacy '
        'policy',
    'uz':
        '[Majburiy] Buyurtma, foydalanish shartlari va maxfiylik siyosatiga '
        'roziman',
  },
  CheckoutStringKeys.checkoutTermsRequired: {
    'ru': 'Подтвердите согласие с условиями заказа',
    'kk': 'Тапсырыс шарттарына келісімді растаңыз',
    'ko': '주문 및 약관 동의를 확인해 주세요',
    'en': 'Please accept the order terms to continue',
    'uz': 'Buyurtma shartlariga rozilikni tasdiqlang',
  },
  CheckoutStringKeys.errorPostalCode: {
    'ru': 'Введите корректный почтовый индекс (5 цифр)',
    'kk': 'Дұрыс пошта индексін енгізіңіз (5 цифр)',
    'ko': '올바른 우편번호(5자리)를 입력해 주세요',
    'en': 'Enter a valid 5-digit postal code',
    'uz': 'To\'g\'ri pochta indeksini kiriting (5 raqam)',
  },
  CheckoutStringKeys.errorRoadAddress: {
    'ru': 'Укажите адрес улицы (кнопка «Поиск» или ввод)',
    'kk': 'Көше мекенжайын көрсетіңіз («Іздеу» батырması)',
    'ko': '도로명 주소를 입력해 주세요 (주소 검색)',
    'en': 'Enter road address (use address search)',
    'uz': 'Ko\'cha manzilini kiriting (qidiruv tugmasi)',
  },
  CheckoutStringKeys.errorDetailAddress: {
    'ru': 'Укажите детальный адрес (квартира, этаж)',
    'kk': 'Толық мекенжайды көрсетіңіз (пәтер, қабат)',
    'ko': '상세주소(동/호)를 입력해 주세요',
    'en': 'Enter detailed address (unit, floor)',
    'uz': 'Batafsil manzilni kiriting',
  },
  CheckoutStringKeys.errorRecipientName: {
    'ru': 'Укажите имя получателя',
    'kk': 'Алушының атын көрсетіңіз',
    'ko': '수령인 이름을 입력해 주세요',
    'en': 'Enter recipient name',
    'uz': 'Qabul qiluvchi ismini kiriting',
  },
  CheckoutStringKeys.errorPhone: {
    'ru': 'Введите номер в формате 010-XXXX-XXXX',
    'kk': 'Нөмірді 010-XXXX-XXXX форматында енгізіңіз',
    'ko': '010-XXXX-XXXX 형식으로 입력해 주세요',
    'en': 'Enter phone as 010-XXXX-XXXX',
    'uz': '010-XXXX-XXXX formatida kiriting',
  },
  CheckoutStringKeys.orderPlaced: {
    'ru': 'Заказ успешно оформлен!',
    'kk': 'Тапсырыс сәтті рәсімделді!',
    'ko': '주문이 완료되었습니다!',
    'en': 'Order placed successfully!',
    'uz': 'Buyurtma muvaffaqiyatli rasmiylashtirildi!',
  },
  CheckoutStringKeys.sellerPromoTitle: {
    'ru': 'Промокод продавца',
    'kk': 'Сатушы промокоды',
    'ko': '판매자 추천 코드',
    'en': 'Seller referral code',
    'uz': 'Sotuvchi promokodi',
  },
  CheckoutStringKeys.sellerPromoHint: {
    'ru': 'Код продавца / блогера',
    'kk': 'Сатушы / блогер коды',
    'ko': '판매자·인플루언서 코드',
    'en': 'Seller / blogger code',
    'uz': 'Sotuvchi / bloger kodi',
  },
  CheckoutStringKeys.apply: {
    'ru': 'Применить',
    'kk': 'Қолдану',
    'ko': '적용',
    'en': 'Apply',
    'uz': 'Qo\'llash',
  },
  CheckoutStringKeys.promoLabel: {
    'ru': 'Промокод',
    'kk': 'Промокод',
    'ko': '프로모션 코드',
    'en': 'Promo code',
    'uz': 'Promokod',
  },
  CheckoutStringKeys.bonusSpendLabel: {
    'ru': 'Списание бонусов (до {percent}%)',
    'kk': 'Бонусты есептен шығару ({percent}% дейін)',
    'ko': '보너스 사용 (최대 {percent}%)',
    'en': 'Bonus deduction (up to {percent}%)',
    'uz': 'Bonus yozish ({percent}% gacha)',
  },
  CheckoutStringKeys.cashbackEarn: {
    'ru': 'Начислим бонусов за заказ',
    'kk': 'Тапсырыс үшін бонус',
    'ko': '주문 보нус 적립',
    'en': 'Bonus earned on this order',
    'uz': 'Buyurtma uchun bonus',
  },
  CheckoutStringKeys.referralDiscountLabel: {
    'ru':
        'Скидка по промокоду: золото {gold}%, серебро {silver}%',
    'kk': 'Промо жеңілдігі: алтын {gold}%, күміс {silver}%',
    'ko': '추천 할인: 골드 {gold}%, 실버 {silver}%',
    'en': 'Referral discount: gold {gold}%, silver {silver}%',
    'uz': 'Promo chegirma: oltin {gold}%, kumush {silver}%',
  },
  CheckoutStringKeys.payableProducts: {
    'ru': 'К оплате (товары)',
    'kk': 'Төлемге (тауарлар)',
    'ko': '결제 금액 (상품)',
    'en': 'Due (products)',
    'uz': 'To\'lov (mahsulotlar)',
  },
  CheckoutStringKeys.daumFallbackHint: {
    'ru': 'Если Daum недоступен — введите индекс и адрес вручную.',
    'kk': 'Daum қосылмаса — индекс пен мекенжайды қолмен енгізіңіз.',
    'ko': '주소 검색이 되지 않으면 우편번호와 주소를 직접 입력해 주세요.',
    'en': 'If address search fails, enter postal code and address manually.',
    'uz': 'Daum ishlamasa, indeks va manzilni qo\'lda kiriting.',
  },
  CheckoutStringKeys.bonusLimitError: {
    'ru': 'Ошибка: Превышен лимит списания бонусов (макс. {percent}%)',
    'kk': 'Қате: бонус есептен шығару лимиті асып кетті (макс. {percent}%)',
    'ko': '보너스 사용 한도(최대 {percent}%)를 초과했습니다',
    'en': 'Bonus deduction limit exceeded (max. {percent}%)',
    'uz': 'Bonus yozish limiti oshib ketdi (maks. {percent}%)',
  },
  CheckoutStringKeys.sellerPromoSignIn: {
    'ru': 'Войдите в профиль, чтобы применить промокод продавца.',
    'kk': 'Сатушы промокодын қолдану үшін профильге кіріңіз.',
    'ko': '판매자 코드를 적용하려면 프로필에서 로그인해 주세요.',
    'en': 'Sign in on your profile to apply a seller referral code.',
    'uz': 'Sotuvchi promokodini qo\'llash uchun profilingizga kiring.',
  },
  CheckoutStringKeys.sellerPromoEmpty: {
    'ru': 'Введите промокод продавца.',
    'kk': 'Сатушы промокодын енгізіңіз.',
    'ko': '판매자 코드를 입력해 주세요.',
    'en': 'Enter a seller referral code.',
    'uz': 'Sotuvchi promokodini kiriting.',
  },
  CheckoutStringKeys.sellerPromoAuthRequired: {
    'ru': 'Войдите в профиль для применения промокода.',
    'kk': 'Промокод үшін профильге кіріңіз.',
    'ko': '코드를 적용하려면 프로필에서 로그인해 주세요.',
    'en': 'Sign in to your profile to apply the code.',
    'uz': 'Promokod uchun profilingizga kiring.',
  },
  CheckoutStringKeys.sellerPromoInvalid: {
    'ru': 'Промокод не найден или неактивен.',
    'kk': 'Промокод табылмады немесе белсенді емес.',
    'ko': '코드를 찾을 수 없거나 사용할 수 없습니다.',
    'en': 'Code not found or inactive.',
    'uz': 'Promokod topilmadi yoki faol emas.',
  },
  CheckoutStringKeys.sellerPromoFailed: {
    'ru': 'Не удалось применить промокод. Попробуйте позже.',
    'kk': 'Промокод қолданылмады. Кейінірек қайталаңыз.',
    'ko': '코드를 적용하지 못했습니다. 잠시 후 다시 시도해 주세요.',
    'en': 'Could not apply the code. Try again later.',
    'uz': 'Promokod qo\'llanmadi. Keyinroq urinib ko\'ring.',
  },
  CheckoutStringKeys.sellerPromoAlreadyLinked: {
    'ru': 'У вас уже привязан другой промокод продавца',
    'kk': 'Сізде басқа сатушы промокоды байланған',
    'ko': '이미 다른 판매자 코드가 연결되어 있습니다',
    'en': 'Another seller referral code is already linked',
    'uz': 'Boshqa sotuvchi promokodi allaqachon bog\'langan',
  },
  CheckoutStringKeys.sellerPromoApplied: {
    'ru': 'Промокод продавца применён. Скидка: золото {gold}%, серебро {silver}%.',
    'kk': 'Сатушы промокоды қолданылды. Жеңілдік: алтын {gold}%, күміс {silver}%.',
    'ko': '판매자 코드가 적용되었습니다. 할인: 골드 {gold}%, 실버 {silver}%.',
    'en': 'Seller code applied. Discount: gold {gold}%, silver {silver}%.',
    'uz': 'Sotuvchi promokodi qo\'llandi. Chegirma: oltin {gold}%, kumush {silver}%.',
  },
  CheckoutStringKeys.sellerPromoLinked: {
    'ru': 'Промокод продавца привязан к профилю.',
    'kk': 'Сатушы промокоды профильге байланды.',
    'ko': '판매자 코드가 프로필에 연결되었습니다.',
    'en': 'Seller code linked to your profile.',
    'uz': 'Sotuvchi promokodi profilga bog\'landi.',
  },
  CheckoutStringKeys.checkoutItemUnavailable: {
    'ru': 'Недоступен',
    'kk': 'Қолжетімсіз',
    'ko': '주문 불가',
    'en': 'Unavailable',
    'uz': 'Mavjud emas',
  },
  CheckoutStringKeys.daumLoadFailed: {
    'ru': 'Не удалось загрузить Daum Postcode ({detail})',
    'kk': 'Daum Postcode жүктелмеді ({detail})',
    'ko': 'Daum 주소 검색을 불러오지 못했습니다 ({detail})',
    'en': 'Failed to load Daum Postcode ({detail})',
    'uz': 'Daum Postcode yuklanmadi ({detail})',
  },
  CheckoutStringKeys.daumServiceUnavailable: {
    'ru': 'Сервис Daum недоступен. Введите адрес вручную.',
    'kk': 'Daum қызметі қолжетімсіз. Мекенжайды қолмен енгізіңіз.',
    'ko': 'Daum 주소 검색을 사용할 수 없습니다. 주소를 직접 입력해 주세요.',
    'en': 'Daum service is unavailable. Enter the address manually.',
    'uz': 'Daum xizmati mavjud emas. Manzilni qo\'lda kiriting.',
  },
};

String checkoutTr(String key, String languageCode) {
  return checkoutLocalizations[key]?[languageCode] ??
      checkoutLocalizations[key]?['en'] ??
      key;
}

String checkoutTrFormat(
  String key,
  String languageCode,
  Map<String, Object?> params,
) {
  return formatL10n(checkoutTr(key, languageCode), params);
}

/// Форматирует сумму в южнокорейских вонах: `₩3,000`.
String formatKrw(int amount) => formatWon(amount);
