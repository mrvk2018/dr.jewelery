/// Строки профиля (привязка аккаунта, удаление аккаунта).
abstract final class ProfileStringKeys {
  static const linkAccountMessage = 'profile_link_account_message';
  static const linkGoogle = 'profile_link_google';
  static const linkApple = 'profile_link_apple';
  static const linkFailed = 'profile_link_failed';
  static const linkSuccess = 'profile_link_success';
  static const deleteAccountButton = 'profile_delete_account_button';
  static const deleteAccountTitle = 'profile_delete_account_title';
  static const deleteAccountWarning = 'profile_delete_account_warning';
  static const deleteAccountCancel = 'profile_delete_account_cancel';
  static const deleteAccountConfirm = 'profile_delete_account_confirm';
  static const deleteAccountFailed = 'profile_delete_account_failed';
  static const deleteAccountSuccess = 'profile_delete_account_success';
  static const myOrders = 'profile_my_orders';
  static const noOrdersYet = 'profile_no_orders';
  static const bonusBalance = 'profile_bonus_balance';
  static const logout = 'profile_logout';
  static const logoutAdmin = 'profile_logout_admin';
  static const adminPanel = 'profile_admin_panel';
  static const sellerPos = 'profile_seller_pos';
  static const adminDeleteTitle = 'profile_admin_delete_title';
  static const adminDeleteMessage = 'profile_admin_delete_message';
  static const ok = 'profile_ok';
  static const orderStatusNew = 'order_status_new';
  static const orderStatusPaid = 'order_status_paid';
  static const orderStatusInTransit = 'order_status_in_transit';
  static const orderStatusDelivered = 'order_status_delivered';
  static const loyaltyCard = 'profile_loyalty_card';
  static const guestDisplayName = 'profile_guest_display_name';
  static const inviteTitle = 'profile_invite_title';
  static const inviteTerms = 'profile_invite_terms';
  static const copyLink = 'profile_copy_link';
  static const shareLink = 'profile_share_link';
  static const linkCopied = 'profile_link_copied';
  static const friendCodeHint = 'profile_friend_code_hint';
  static const activateReferral = 'profile_activate_referral';
  static const referralApplied = 'profile_referral_applied';
  static const referralInvalid = 'profile_referral_invalid';
  static const referralAlready = 'profile_referral_already';
  static const referralHasOrders = 'profile_referral_has_orders';
  static const referralSelf = 'profile_referral_self';
  static const referralFailed = 'profile_referral_failed';
  static const referralAccountLinkRequired = 'profile_referral_account_link_required';
}

const _profileStrings = <String, Map<String, String>>{
  ProfileStringKeys.linkAccountMessage: {
    'ru':
        'Войдите через Google или Apple, чтобы сохранить бонусы и заказы при '
        'смене телефона или переустановке приложения.',
    'kk':
        'Google немесе Apple арқылы кіріңіз — телефон ауыстырғанда немесе '
        'қосымшаны қайта орнатқанда бонустар мен тапсырыстар сақталады.',
    'ko':
        'Google 또는 Apple로 로그인하면 스마트폰을 바꾸거나 앱을 삭제해도 '
        '적립된 보너스와 주문 내역을 안전하게 유지할 수 있습니다.',
    'en':
        'Sign in with Google or Apple to keep your bonus balance and order '
        'history when you change phones or reinstall the app.',
    'uz':
        'Google yoki Apple orqali kiring — telefon almashtirganda yoki '
        'ilovani qayta o\'rnatganda bonuslar va buyurtmalar saqlanadi.',
  },
  ProfileStringKeys.linkGoogle: {
    'ru': 'Войти через Google',
    'kk': 'Google арқылы кіру',
    'ko': 'Google로 로그인',
    'en': 'Sign in with Google',
    'uz': 'Google orqali kirish',
  },
  ProfileStringKeys.linkApple: {
    'ru': 'Войти через Apple',
    'kk': 'Apple арқылы кіру',
    'ko': 'Apple로 로그인',
    'en': 'Sign in with Apple',
    'uz': 'Apple orqali kirish',
  },
  ProfileStringKeys.linkFailed: {
    'ru': 'Не удалось привязать аккаунт. Попробуйте позже.',
    'kk': 'Тіркелгіні байлау сәтсіз аяқталды. Кейінірек қайталаңыз.',
    'ko': '계정 연결에 실패했습니다. 잠시 후 다시 시도해 주세요.',
    'en': 'Could not link your account. Please try again.',
    'uz': 'Hisobni bog\'lab bo\'lmadi. Keyinroq urinib ko\'ring.',
  },
  ProfileStringKeys.linkSuccess: {
    'ru': 'Аккаунт привязан. Данные сохранены для этого входа.',
    'kk': 'Тіркелгі байланды. Деректер осы кіру үшін сақталды.',
    'ko': '계정이 연결되었습니다. 데이터가 이 기기에 안전하게 저장됩니다.',
    'en': 'Account linked. Your rewards and orders are now tied to this sign-in.',
    'uz': 'Hisob bog\'landi. Ma\'lumotlar ushbu kirish uchun saqlandi.',
  },
  ProfileStringKeys.deleteAccountButton: {
    'ru': 'Удалить аккаунт',
    'kk': 'Тіркелгіні жою',
    'ko': '회원 탈퇴',
    'en': 'Delete Account',
    'uz': 'Hisobni o\'chirish',
  },
  ProfileStringKeys.deleteAccountTitle: {
    'ru': 'Удаление аккаунта',
    'kk': 'Тіркелгіні жою',
    'ko': '회원 탈퇴',
    'en': 'Delete account',
    'uz': 'Hisobni o\'chirish',
  },
  ProfileStringKeys.deleteAccountWarning: {
    'ko':
        '정말로 회원 탈퇴를 진행하시겠습니까? 탈퇴 완료 시 계정 정보는 영구 삭제되며 복구가 불가능합니다. 또한, 현재까지 적립된 모든 마일리지, 보유하신 쿠폰, 등급별 혜택 및 구매 내역이 전액 소멸되며 이에 대한 재복구는 지원되지 않습니다.',
    'ru':
        'Вы действительно хотите безвозвратно удалить свой аккаунт? Данное действие является необратимым. При удалении профиля все накопленные бонусы, персональные скидки, история заказов и статус в программе лояльности будут полностью аннулированы без возможности восстановления.',
    'en':
        'Are you sure you want to permanently delete your account? This action is irreversible. Upon account deletion, all accumulated bonuses, personal discounts, order history, and loyalty program rewards will be permanently forfeited and cannot be recovered.',
    'kk':
        'Тіркелгіңізді біржола жойғыңыз келетініне сенімдісіз бе? Бұл әрекетті кері қайтару мүмкін емес. Профильді жойған кезде барлық жиналған бонустар, жеке жеңілдіктер, тапсырыстар тарихы және адалдық бағдарламасындағы мәртебеңіз қалпына келтіру құқығысыз толықтай жойылады.',
    'uz':
        'Hisobingizni butunlay o\'chirmoqchimisiz? Ushbu amalni orqaga qaytarib bo\'lmaydi. Profil o\'chirilganda, barcha to\'plangan bonuslar, shaxsiy chegirmalar, buyurtmalar tarixi va sodiqlik dasturidagi maqomingiz qayta tiklash imkoniyatisiz to\'liq bekor qilinadi.',
  },
  ProfileStringKeys.deleteAccountCancel: {
    'ru': 'Отмена',
    'kk': 'Бас тарту',
    'ko': '취소',
    'en': 'Cancel',
    'uz': 'Bekor qilish',
  },
  ProfileStringKeys.deleteAccountConfirm: {
    'ru': 'Удалить',
    'kk': 'Жою',
    'ko': '탈퇴',
    'en': 'Delete',
    'uz': 'O\'chirish',
  },
  ProfileStringKeys.deleteAccountFailed: {
    'ru': 'Не удалось удалить аккаунт. Попробуйте позже или обратитесь в поддержку.',
    'kk': 'Тіркелгіні жою мүмкін болмады. Кейінірек қайталаңыз.',
    'ko': '회원 탈퇴에 실패했습니다. 잠시 후 다시 시도해 주세요.',
    'en': 'Could not delete your account. Please try again or contact support.',
    'uz': 'Hisobni o\'chirib bo\'lmadi. Keyinroq urinib ko\'ring.',
  },
  ProfileStringKeys.deleteAccountSuccess: {
    'ru': 'Аккаунт удалён. Создана новая гостевая сессия.',
    'kk': 'Тіркелгі жойылды. Жаңа қонақ сессиясы ашылды.',
    'ko': '회원 탈퇴가 완료되었습니다.',
    'en': 'Your account was deleted. A new guest session was started.',
    'uz': 'Hisob o\'chirildi. Yangi mehmon sessiyasi boshlandi.',
  },
  ProfileStringKeys.myOrders: {
    'ru': 'Мои заказы',
    'kk': 'Менің тапсырыстарым',
    'ko': '주문 내역',
    'en': 'My orders',
    'uz': 'Buyurtmalarim',
  },
  ProfileStringKeys.noOrdersYet: {
    'ru': 'У вас пока нет заказов',
    'kk': 'Әзірге тапсырыстар жоқ',
    'ko': '주문 내역이 없습니다',
    'en': 'You have no orders yet',
    'uz': 'Hozircha buyurtmalar yo\'q',
  },
  ProfileStringKeys.bonusBalance: {
    'ru': 'Бонусный баланс',
    'kk': 'Бонус балансы',
    'ko': '보너스 잔액',
    'en': 'Bonus balance',
    'uz': 'Bonus balansi',
  },
  ProfileStringKeys.logout: {
    'ru': 'Выйти',
    'kk': 'Шығу',
    'ko': '로그아웃',
    'en': 'Sign out',
    'uz': 'Chiqish',
  },
  ProfileStringKeys.logoutAdmin: {
    'ru': 'Выйти из админки',
    'kk': 'Админнен шығу',
    'ko': '관리자 모드 종료',
    'en': 'Exit admin',
    'uz': 'Admindan chiqish',
  },
  ProfileStringKeys.adminPanel: {
    'ru': 'Панель управления',
    'kk': 'Басқару панелі',
    'ko': '관리자 패널',
    'en': 'Admin panel',
    'uz': 'Boshqaruv paneli',
  },
  ProfileStringKeys.sellerPos: {
    'ru': 'Касса продавца (POS)',
    'kk': 'Сатушы кассасы (POS)',
    'ko': '판매자 POS',
    'en': 'Seller POS',
    'uz': 'Sotuvchi kassasi (POS)',
  },
  ProfileStringKeys.adminDeleteTitle: {
    'ru': 'Ограничение профиля',
    'kk': 'Профиль шектеуі',
    'ko': '프로필 제한',
    'en': 'Profile restriction',
    'uz': 'Profil cheklovi',
  },
  ProfileStringKeys.adminDeleteMessage: {
    'ru':
        'Аккаунт администратора не может быть удален напрямую из приложения. '
        'Пожалуйста, свяжитесь с главным офисом или поддержкой для передачи '
        'прав управления.',
    'kk':
        'Әкімші тіркелгісін қосымшадан тікелей жоюға болмайды. Бас кеңсе '
        'немесе қолдау қызметіне хабарласыңыз.',
    'ko':
        '관리자 계정은 앱에서 직접 삭제할 수 없습니다. 본사 또는 고객센터에 '
        '문의해 권한 이전을 진행해 주세요.',
    'en':
        'Admin accounts cannot be deleted in the app. Contact headquarters or '
        'support to transfer admin rights.',
    'uz':
        'Admin hisobini ilovadan to\'g\'ridan-to\'g\'ri o\'chirib bo\'lmaydi. '
        'Bosh ofis yoki qo\'llab-quvvatlash bilan bog\'laning.',
  },
  ProfileStringKeys.ok: {
    'ru': 'ОК',
    'kk': 'ОК',
    'ko': '확인',
    'en': 'OK',
    'uz': 'OK',
  },
  ProfileStringKeys.orderStatusNew: {
    'ru': 'Новый',
    'kk': 'Жаңа',
    'ko': '신규',
    'en': 'New',
    'uz': 'Yangi',
  },
  ProfileStringKeys.orderStatusPaid: {
    'ru': 'Оплачен',
    'kk': 'Төленген',
    'ko': '결제 완료',
    'en': 'Paid',
    'uz': 'To\'langan',
  },
  ProfileStringKeys.orderStatusInTransit: {
    'ru': 'В пути',
    'kk': 'Жолда',
    'ko': '배송 중',
    'en': 'In transit',
    'uz': 'Yo\'lda',
  },
  ProfileStringKeys.orderStatusDelivered: {
    'ru': 'Доставлен',
    'kk': 'Жеткізілді',
    'ko': '배송 완료',
    'en': 'Delivered',
    'uz': 'Yetkazildi',
  },
  ProfileStringKeys.guestDisplayName: {
    'ru': 'Покупатель',
    'kk': 'Сатып алушы',
    'ko': '고객',
    'en': 'Customer',
    'uz': 'Xaridor',
  },
  ProfileStringKeys.loyaltyCard: {
    'ru': 'Карта лояльности',
    'kk': 'Адалдық картасы',
    'ko': '멤버십 카드',
    'en': 'Loyalty card',
    'uz': 'Sodiqlik kartasi',
  },
  ProfileStringKeys.inviteTitle: {
    'ru': 'Пригласи друга — получи 10 000 ₩',
    'kk': 'Досыңды шақыр — 10 000 ₩ ал',
    'ko': '친구 초대하고 10,000₩ 받기',
    'en': 'Invite a friend — get ₩10,000',
    'uz': 'Do\'stni taklif qiling — 10 000 ₩ oling',
  },
  ProfileStringKeys.inviteTerms: {
    'ru': 'Друг получит 10 000 ₩ при регистрации, а вы получите 10 000 ₩ после его первой покупки.',
    'kk': 'Досыңыз тіркелгенде 10 000 ₩ алады, ал сіз оның алғашқы сатып алуынан кейін 10 000 ₩ аласыз.',
    'ko': '친구는 가입 시 10,000₩을 받고, 친구의 첫 구매 후 회원님도 10,000₩을 받습니다.',
    'en': 'Your friend gets ₩10,000 when they join, and you get ₩10,000 after their first purchase.',
    'uz': 'Do\'stingiz ro\'yxatdan o\'tganda 10 000 ₩ oladi, siz esa uning birinchi xaridiдан keyin 10 000 ₩ olasiz.',
  },
  ProfileStringKeys.copyLink: {
    'ru': 'Скопировать ссылку',
    'kk': 'Сілтемені көшіру',
    'ko': '링크 복사',
    'en': 'Copy link',
    'uz': 'Havolani nusxalash',
  },
  ProfileStringKeys.shareLink: {
    'ru': 'Поделиться',
    'kk': 'Бөлісу',
    'ko': '공유',
    'en': 'Share',
    'uz': 'Ulashish',
  },
  ProfileStringKeys.linkCopied: {
    'ru': 'Ссылка скопирована',
    'kk': 'Сілтеме көшірілді',
    'ko': '링크가 복사되었습니다',
    'en': 'Link copied',
    'uz': 'Havola nusxalandi',
  },
  ProfileStringKeys.friendCodeHint: {
    'ru': 'Есть реферальный код друга?',
    'kk': 'Достың реферал коды бар ма?',
    'ko': '친구 추천 코드가 있나요?',
    'en': 'Have a friend\'s referral code?',
    'uz': 'Do\'stning referal kodi bormi?',
  },
  ProfileStringKeys.activateReferral: {
    'ru': 'Активировать +10 000 ₩',
    'kk': 'Белсендіру +10 000 ₩',
    'ko': '+10,000₩ 적용',
    'en': 'Activate +₩10,000',
    'uz': 'Faollashtirish +10 000 ₩',
  },
  ProfileStringKeys.referralApplied: {
    'ru': 'Код принят: +10 000 ₩ на бонусный счёт',
    'kk': 'Код қабылданды: бонус шотына +10 000 ₩',
    'ko': '코드가 적용되었습니다. 보너스 10,000₩',
    'en': 'Code applied: +₩10,000 on your bonus balance',
    'uz': 'Kod qabul qilindi: bonus hisobiga +10 000 ₩',
  },
  ProfileStringKeys.referralInvalid: {
    'ru': 'Промокод не найден',
    'kk': 'Промокод табылмады',
    'ko': '프로모 코드를 찾을 수 없습니다',
    'en': 'Promo code not found',
    'uz': 'Promokod topilmadi',
  },
  ProfileStringKeys.referralAlready: {
    'ru': 'Реферальный код уже применён',
    'kk': 'Реферал код бұрын қолданылған',
    'ko': '추천 코드가 이미 적용되었습니다',
    'en': 'A referral code is already applied',
    'uz': 'Referal kod allaqachon qo\'llangan',
  },
  ProfileStringKeys.referralHasOrders: {
    'ru': 'Код можно применить только до первой покупки',
    'kk': 'Кодты тек алғашқы сатып алуға дейін қолдануға болады',
    'ko': '첫 구매 전에만 코드를 적용할 수 있습니다',
    'en': 'The code can only be used before the first purchase',
    'uz': 'Kodni faqat birinchi xaridgacha qo\'llash mumkin',
  },
  ProfileStringKeys.referralSelf: {
    'ru': 'Нельзя использовать свой код',
    'kk': 'Өз кодыңызды қолдануға болмайды',
    'ko': '본인 코드는 사용할 수 없습니다',
    'en': 'You cannot use your own code',
    'uz': 'O\'z kodingizni ishlatib bo\'lmaydi',
  },
  ProfileStringKeys.referralFailed: {
    'ru': 'Не удалось применить код',
    'kk': 'Кодты қолдану мүмкін болмады',
    'ko': '코드를 적용하지 못했습니다',
    'en': 'Could not apply the code',
    'uz': 'Kodni qo\'llab bo\'lmadi',
  },
  ProfileStringKeys.referralAccountLinkRequired: {
    'ru':
        'Сначала войдите через Google или Apple — так можно активировать код '
        'друга и получить 10 000 ₩ на бонусный счёт.',
    'kk':
        'Алдымен Google немесе Apple арқылы кіріңіз — достың кодын '
        'белсендіріп, бонус шотына 10 000 ₩ алу үшін.',
    'ko':
        '먼저 Google 또는 Apple로 로그인하세요. 친구 추천 코드를 적용하고 '
        '보너스 10,000₩을 받으려면 계정 연결이 필요합니다.',
    'en':
        'Sign in with Google or Apple first to activate a friend\'s referral '
        'code and receive ₩10,000 in bonus balance.',
    'uz':
        'Avval Google yoki Apple orqali kiring — do\'st kodingizni faollashtirib '
        'va bonus hisobiga 10 000 ₩ olish uchun.',
  },
};

String profileTr(String key, String languageCode) {
  return _profileStrings[key]?[languageCode] ??
      _profileStrings[key]?['en'] ??
      key;
}
