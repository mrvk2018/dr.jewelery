import 'l10n_format.dart';

/// Ключи строк обратной связи.
abstract final class SupportStringKeys {
  static const feedbackButton = 'feedback_button';
  static const feedbackTitle = 'feedback_title';
  static const feedbackHint = 'feedback_hint';
  static const feedbackSend = 'feedback_send';
  static const feedbackSuccess = 'feedback_success';
  static const feedbackEmpty = 'feedback_empty';
  static const contactSellerSupport = 'contact_seller_support';
  static const contactAdminFallback = 'contact_admin_fallback';
  static const contactSellerFallback = 'contact_seller_fallback';
  static const contactCopied = 'contact_copied';
  static const contactUnavailable = 'contact_unavailable';
  static const contactBrandSupportTitle = 'contact_brand_support_title';
  static const contactYourConsultant = 'contact_your_consultant';
  static const contactPhoneLabel = 'contact_phone_label';
  static const contactCallAction = 'contact_call_action';
  static const contactSmsAction = 'contact_sms_action';
  static const contactWhatsAppAction = 'contact_whatsapp_action';
  static const contactCopyForTgKakao = 'contact_copy_for_tg_kakao';
  static const contactOpenMessengerAction = 'contact_open_messenger_action';
  static const installAppTitle = 'install_app_title';
  static const installAppAndroid = 'install_app_android';
  static const installAppAndroidHint = 'install_app_android_hint';
  static const installAppIosTitle = 'install_app_ios_title';
  static const installAppIosStepShare = 'install_app_ios_step_share';
  static const installAppIosStepHome = 'install_app_ios_step_home';
}

const supportLocalizations = <String, Map<String, String>>{
  SupportStringKeys.feedbackButton: {
    'ru': 'Обратная связь',
    'kk': 'Кері байланыс',
    'ko': '문의하기 / 고객센터',
    'en': 'Feedback',
    'uz': 'Kayta aloqa',
  },
  SupportStringKeys.feedbackTitle: {
    'ru': 'Обратная связь',
    'kk': 'Кері байланыс',
    'ko': '문의하기 / 고객-센터',
    'en': 'Feedback',
    'uz': 'Kayta aloqa',
  },
  SupportStringKeys.feedbackHint: {
    'ru':
        'Напишите благодарность, вопрос, жалобу или сообщите об ошибке — мы обязательно ответим…',
    'kk':
        'Алғыс, сұрақ, шағым немесе қате туралы жазыңыз — міндетті түрде жауап береміз…',
    'ko':
        '감사 인사, 문의, 불만 또는 오류를 남겨 주세요. 빠르게 답변드리겠습니다…',
    'en':
        'Share thanks, ask a question, leave a complaint, or report a bug — we will respond…',
    'uz':
        'Minnatdorchilik, savol, shikoyat yoki xato haqida yozing — albatta javob beramiz…',
  },
  SupportStringKeys.feedbackSend: {
    'ru': 'Отправить',
    'kk': 'Жіберу',
    'ko': '보내기',
    'en': 'Send',
    'uz': 'Yuborish',
  },
  SupportStringKeys.feedbackSuccess: {
    'ru': 'Спасибо! Ваше сообщение отправлено в службу поддержки.',
    'kk': 'Рақмет! Хабарламаңыз қолдау қызметіне жіберілді.',
    'ko': '감사합니다! 메시지가 고객센터로 전송되었습니다.',
    'en': 'Thank you! Your message was sent to our support team.',
    'uz': 'Rahmat! Xabaringiz qo\'llab-quvvatlash xizmatiga yuborildi.',
  },
  SupportStringKeys.feedbackEmpty: {
    'ru': 'Пожалуйста, введите текст сообщения.',
    'kk': 'Хабарлама мәтінін енгізіңіз.',
    'ko': '메시지를 입력해 주세요.',
    'en': 'Please enter your message.',
    'uz': 'Iltimos, xabar matnini kiriting.',
  },
  SupportStringKeys.contactSellerSupport: {
    'ru': 'Связаться с продавцом / Поддержка',
    'kk': 'Сатушымен / қолдау',
    'ko': '판매자 / 고객지원 문의',
    'en': 'Contact seller / Support',
    'uz': 'Sotuvchi / qo\'llab-quvvatlash',
  },
  SupportStringKeys.contactAdminFallback: {
    'ru': 'Администратор магазина',
    'kk': 'Дүкен әкімшісі',
    'ko': '매장 관리자',
    'en': 'Store admin',
    'uz': 'Do\'kon admini',
  },
  SupportStringKeys.contactSellerFallback: {
    'ru': 'Ваш продавец',
    'kk': 'Сатушыңыз',
    'ko': '담당 판매자',
    'en': 'Your seller',
    'uz': 'Sotuvchingiz',
  },
  SupportStringKeys.contactCopied: {
    'ru': 'Контакт {name} скопирован: {contact}',
    'kk': '{name} байланысы көшірілді: {contact}',
    'ko': '{name} 연락처가 복사되었습니다: {contact}',
    'en': 'Copied {name} contact: {contact}',
    'uz': '{name} kontakti nusxalandi: {contact}',
  },
  SupportStringKeys.contactUnavailable: {
    'ru': 'Контакт поддержки временно недоступен.',
    'kk': 'Қолдау байланысы уақытша қолжетімсіз.',
    'ko': '지원 연락처를 불러올 수 없습니다.',
    'en': 'Support contact is temporarily unavailable.',
    'uz': 'Qo\'llab-quvvatlash kontakti mavjud emas.',
  },
  SupportStringKeys.contactBrandSupportTitle: {
    'ru': 'Поддержка Dr. Jewelry',
    'kk': 'Dr. Jewelry қолдауы',
    'ko': '닥터 유벨리르카 고객지원',
    'en': 'Dr. Jewelry Support',
    'uz': 'Dr. Jewelry qo\'llab-quvvatlash',
  },
  SupportStringKeys.contactYourConsultant: {
    'ru': 'Ваш консультант: {name}',
    'kk': 'Кеңесшіңіз: {name}',
    'ko': '담당 상담원: {name}',
    'en': 'Your consultant: {name}',
    'uz': 'Sizning maslahatchingiz: {name}',
  },
  SupportStringKeys.contactPhoneLabel: {
    'ru': 'Телефон',
    'kk': 'Телефон',
    'ko': '전화번호',
    'en': 'Phone',
    'uz': 'Telefon',
  },
  SupportStringKeys.contactCallAction: {
    'ru': 'Позвонить',
    'kk': 'Қоңырау шалу',
    'ko': '전화 걸기',
    'en': 'Call',
    'uz': 'Qo\'ng\'iroq qilish',
  },
  SupportStringKeys.contactSmsAction: {
    'ru': 'SMS',
    'kk': 'SMS',
    'ko': '문자(SMS)',
    'en': 'SMS',
    'uz': 'SMS',
  },
  SupportStringKeys.contactWhatsAppAction: {
    'ru': 'WhatsApp',
    'kk': 'WhatsApp',
    'ko': 'WhatsApp',
    'en': 'WhatsApp',
    'uz': 'WhatsApp',
  },
  SupportStringKeys.contactCopyForTgKakao: {
    'ru': 'Скопировать номер (для Telegram / KakaoTalk)',
    'kk': 'Нөмірді көшіру (Telegram / KakaoTalk)',
    'ko': '번호 복사 (텔레그램 / 카카오톡용)',
    'en': 'Copy number (for Telegram / KakaoTalk)',
    'uz': 'Raqamni nusxalash (Telegram / KakaoTalk)',
  },
  SupportStringKeys.contactOpenMessengerAction: {
    'ru': 'Открыть мессенджер',
    'kk': 'Мессенджерді ашу',
    'ko': '메신저 열기',
    'en': 'Open messenger',
    'uz': 'Messengerni ochish',
  },
  SupportStringKeys.installAppTitle: {
    'ru': 'Установить приложение',
    'kk': 'Қолданбаны орнату',
    'ko': '앱 설치',
    'en': 'Install the app',
    'uz': 'Ilovani o\'rnatish',
  },
  SupportStringKeys.installAppAndroid: {
    'ru': 'Android',
    'kk': 'Android',
    'ko': 'Android',
    'en': 'Android',
    'uz': 'Android',
  },
  SupportStringKeys.installAppAndroidHint: {
    'ru': 'Google Play — код продавца сохранится при входе',
    'kk': 'Google Play — сатушы коды сақталады',
    'ko': 'Google Play — 판매자 코드가 자동 저장됩니다',
    'en': 'Google Play — your seller code is kept when you sign in',
    'uz': 'Google Play — sotuvchi kodi saqlanadi',
  },
  SupportStringKeys.installAppIosTitle: {
    'ru': 'iPhone (Safari)',
    'kk': 'iPhone (Safari)',
    'ko': 'iPhone (Safari)',
    'en': 'iPhone (Safari)',
    'uz': 'iPhone (Safari)',
  },
  SupportStringKeys.installAppIosStepShare: {
    'ru': 'Нажмите «Поделиться»',
    'kk': '«Бөлісу» батырмасын басыңыз',
    'ko': '«공유»를 탭하세요',
    'en': 'Tap Share',
    'uz': '«Ulashish» ni bosing',
  },
  SupportStringKeys.installAppIosStepHome: {
    'ru': 'Выберите «На экран Домой» — код продавца сохраняется автоматически',
    'kk': '«Үй экранына» — сатушы коды автоматты сақталады',
    'ko': '«홈 화면에 추가» — 판매자 코드가 자동 저장됩니다',
    'en': 'Add to Home Screen — seller code is saved automatically',
    'uz': '«Uy ekraniga» — sotuvchi kodi avtomatik saqlanadi',
  },
};

String supportTr(String key, String languageCode) {
  return supportLocalizations[key]?[languageCode] ??
      supportLocalizations[key]?['en'] ??
      key;
}

String supportTrFormat(
  String key,
  String languageCode,
  Map<String, Object?> params,
) {
  return formatL10n(supportTr(key, languageCode), params);
}
