import 'l10n_format.dart';

export 'app_language.dart';

/// Ключи строк экрана оплаты.
abstract final class PaymentStringKeys {
  static const title = 'payment_title';
  static const totalToPay = 'total_to_pay';
  static const selectMethod = 'select_method';
  static const appCard = 'app_card';
  static const appCardSubtitle = 'app_card_subtitle';
  static const kakaoPay = 'kakao_pay';
  static const tossPay = 'toss_pay';
  static const bankTransfer = 'bank_transfer';
  static const bankTransferSubtitle = 'bank_transfer_subtitle';
  static const bankDetailsTitle = 'bank_details_title';
  static const accountNumber = 'account_number';
  static const recipient = 'recipient';
  static const copy = 'copy';
  static const copied = 'copied';
  static const confirmPay = 'confirm_pay';
  static const selectBank = 'select_bank';
  static const loadingKb = 'loading_kb';
  static const loadingShinhan = 'loading_shinhan';
  static const loadingWoori = 'loading_woori';
  static const loadingHana = 'loading_hana';
  static const loadingNh = 'loading_nh';
  static const loadingKakao = 'loading_kakao';
  static const loadingToss = 'loading_toss';
  static const successTitle = 'success_title';
  static const successSubtitlePaid = 'success_subtitle_paid';
  static const successSubtitleAwaiting = 'success_subtitle_awaiting';
  static const backToHome = 'back_to_home';
  static const errorSelectMethod = 'error_select_method';
  static const errorSelectBank = 'error_select_bank';
  static const paymentCancelled = 'payment_cancelled';
  static const paymentFailed = 'payment_failed';
  static const recipientName = 'recipient_name_value';
  static const loadingSkladCheck = 'loading_sklad_check';
  static const soldOutTitle = 'sold_out_title';
  static const soldOutMessage = 'sold_out_message';
  static const soldOutOk = 'sold_out_ok';
  static const loadingBankConfirm = 'loading_bank_confirm';
  static const tossMethodHint = 'toss_method_hint';
  static const payViaToss = 'pay_via_toss';
  static const tossPayButton = 'toss_pay_button';
  static const tossLoadingWidgets = 'toss_loading_widgets';
  static const tossInitFailedWeb = 'toss_init_failed_web';
  static const tossStartFailed = 'toss_start_failed';
  static const tossWidgetLoadFailed = 'toss_widget_load_failed';
  static const tossCancelledOrDeclined = 'toss_cancelled_or_declined';
  static const tossIncompleteReturn = 'toss_incomplete_return';
  static const tossConfirming = 'toss_confirming';
  static const tossConfirmFailed = 'toss_confirm_failed';
  static const tossConfirmTimeout = 'toss_confirm_timeout';
  static const tossConfirmError = 'toss_confirm_error_prefix';
  static const tossClientKeyMissing = 'toss_client_key_missing';
  static const guestCustomer = 'guest_customer';
  static const alreadyPaidRecheck = 'already_paid_recheck';
  static const reconcilingPayment = 'reconciling_payment';
}

const paymentLocalizations = <String, Map<String, String>>{
  PaymentStringKeys.title: {
    'ru': 'Оплата',
    'kk': 'Төлем',
    'ko': '결제',
    'en': 'Payment',
    'uz': 'To\'lov',
  },
  PaymentStringKeys.totalToPay: {
    'ru': 'Итого к оплате',
    'kk': 'Төлем сомасы',
    'ko': '결제 금액',
    'en': 'Total to pay',
    'uz': 'To\'lov summasi',
  },
  PaymentStringKeys.selectMethod: {
    'ru': 'Способ оплаты',
    'kk': 'Төлем тәсілі',
    'ko': '결제 수단',
    'en': 'Payment method',
    'uz': 'To\'lov usuli',
  },
  PaymentStringKeys.appCard: {
    'ru': 'Быстрая оплата картой банка',
    'kk': 'Банк картасымен жылдам төлем',
    'ko': '앱카드',
    'en': 'App Card (Bank App)',
    'uz': 'Bank ilovasi orqali tez to\'lov',
  },
  PaymentStringKeys.appCardSubtitle: {
    'ru': 'App-to-App · KB, Shinhan, Woori, Hana, NH',
    'kk': 'App-to-App · KB, Shinhan, Woori, Hana, NH',
    'ko': '앱카드 · KB, 신한, 우리, 하나, NH',
    'en': 'App-to-App · KB, Shinhan, Woori, Hana, NH',
    'uz': 'App-to-App · KB, Shinhan, Woori, Hana, NH',
  },
  PaymentStringKeys.kakaoPay: {
    'ru': 'KakaoPay',
    'kk': 'KakaoPay',
    'ko': '카카오페이',
    'en': 'KakaoPay',
    'uz': 'KakaoPay',
  },
  PaymentStringKeys.tossPay: {
    'ru': 'TossPay',
    'kk': 'TossPay',
    'ko': '토스페이',
    'en': 'TossPay',
    'uz': 'TossPay',
  },
  PaymentStringKeys.bankTransfer: {
    'ru': 'Банковский перевод',
    'kk': 'Банк аударымы',
    'ko': '무통장입금',
    'en': 'Bank Transfer',
    'uz': 'Bank o\'tkazmasi',
  },
  PaymentStringKeys.bankTransferSubtitle: {
    'ru': 'Перевод на счёт Hana Bank',
    'kk': 'Hana Bank шотына аудару',
    'ko': '하나은행 계좌이체',
    'en': 'Transfer to Hana Bank account',
    'uz': 'Hana Bank hisobiga o\'tkazma',
  },
  PaymentStringKeys.bankDetailsTitle: {
    'ru': 'Реквизиты для перевода',
    'kk': 'Аударым деректемелері',
    'ko': '입금 계좌 정보',
    'en': 'Transfer details',
    'uz': 'O\'tkazma rekvizitlari',
  },
  PaymentStringKeys.accountNumber: {
    'ru': 'Номер счёта',
    'kk': 'Шот нөмірі',
    'ko': '계좌번호',
    'en': 'Account number',
    'uz': 'Hisob raqami',
  },
  PaymentStringKeys.recipient: {
    'ru': 'Получатель',
    'kk': 'Алушы',
    'ko': '예금주',
    'en': 'Recipient',
    'uz': 'Qabul qiluvchi',
  },
  PaymentStringKeys.recipientName: {
    'ru': 'Dr.Jewelry',
    'kk': 'Dr.Jewelry',
    'ko': 'Dr.Jewelry',
    'en': 'Dr.Jewelry',
    'uz': 'Dr.Jewelry',
  },
  PaymentStringKeys.copy: {
    'ru': 'Скопировать',
    'kk': 'Көшіру',
    'ko': '복사',
    'en': 'Copy',
    'uz': 'Nusxalash',
  },
  PaymentStringKeys.copied: {
    'ru': 'Реквизиты скопированы',
    'kk': 'Деректемелер көшірілді',
    'ko': '계좌 정보가 복사되었습니다',
    'en': 'Account details copied',
    'uz': 'Rekvizitlar nusxalandi',
  },
  PaymentStringKeys.confirmPay: {
    'ru': 'Подтвердить и оплатить',
    'kk': 'Растау және төлеу',
    'ko': '결제 확인',
    'en': 'Confirm & Pay',
    'uz': 'Tasdiqlash va to\'lash',
  },
  PaymentStringKeys.selectBank: {
    'ru': 'Выберите банк',
    'kk': 'Банкті таңдаңыз',
    'ko': '은행 선택',
    'en': 'Select a bank',
    'uz': 'Bankni tanlang',
  },
  PaymentStringKeys.loadingKb: {
    'ru': 'Переход в приложение банка KB Pay…',
    'kk': 'KB Pay қосымшасына өту…',
    'ko': 'KB Pay 앱으로 이동 중…',
    'en': 'Opening KB Pay app…',
    'uz': 'KB Pay ilovasiga o\'tish…',
  },
  PaymentStringKeys.loadingShinhan: {
    'ru': 'Открытие Shinhan SOL Pay…',
    'kk': 'Shinhan SOL Pay ашылуда…',
    'ko': '신한 SOL Pay 실행 중…',
    'en': 'Opening Shinhan SOL Pay…',
    'uz': 'Shinhan SOL Pay ochilmoqda…',
  },
  PaymentStringKeys.loadingWoori: {
    'ru': 'Открытие шлюза Woori Won Pay…',
    'kk': 'Woori Won Pay шлюзі ашылуда…',
    'ko': '우리 Won Pay 연결 중…',
    'en': 'Opening Woori Won Pay gateway…',
    'uz': 'Woori Won Pay ochilmoqda…',
  },
  PaymentStringKeys.loadingHana: {
    'ru': 'Переход в Hana 1Q Pay…',
    'kk': 'Hana 1Q Pay-ға өту…',
    'ko': '하나 1Q Pay로 이동 중…',
    'en': 'Opening Hana 1Q Pay…',
    'uz': 'Hana 1Q Pay ochilmoqda…',
  },
  PaymentStringKeys.loadingNh: {
    'ru': 'Открытие NH Pay…',
    'kk': 'NH Pay ашылуда…',
    'ko': 'NH Pay 실행 중…',
    'en': 'Opening NH Pay…',
    'uz': 'NH Pay ochilmoqda…',
  },
  PaymentStringKeys.loadingKakao: {
    'ru': 'Открытие KakaoPay…',
    'kk': 'KakaoPay ашылуда…',
    'ko': '카카오페이 실행 중…',
    'en': 'Opening KakaoPay…',
    'uz': 'KakaoPay ochilmoqda…',
  },
  PaymentStringKeys.loadingToss: {
    'ru': 'Открытие TossPay…',
    'kk': 'TossPay ашылуда…',
    'ko': '토스페이 실행 중…',
    'en': 'Opening TossPay…',
    'uz': 'TossPay ochilmoqda…',
  },
  PaymentStringKeys.successTitle: {
    'ru': 'Заказ успешно оформлен!',
    'kk': 'Тапсырыс сәтті рәсімделді!',
    'ko': '주문이 완료되었습니다!',
    'en': 'Order placed successfully!',
    'uz': 'Buyurtma muvaffaqiyatli rasmiylashtirildi!',
  },
  PaymentStringKeys.successSubtitlePaid: {
    'ru': 'Оплата прошла успешно. Мы уже готовим ваш заказ.',
    'kk': 'Төлем сәтті өтті. Тапсырысыңыз дайындалуда.',
    'ko': '결제가 완료되었습니다. 주문을 준비 중입니다.',
    'en': 'Payment successful. We are preparing your order.',
    'uz': 'To\'lov muvaffaqiyatli. Buyurtmangiz tayyorlanmoqda.',
  },
  PaymentStringKeys.successSubtitleAwaiting: {
    'ru': 'Ожидает оплаты. Переведите сумму на указанные реквизиты.',
    'kk': 'Төлем күтілуде. Көрсетілген деректемелерге аударыңыз.',
    'ko': '입금 대기 중입니다. 안내 계좌로 입금해 주세요.',
    'en': 'Awaiting payment. Please transfer to the account provided.',
    'uz': 'To\'lov kutilmoqda. Ko\'rsatilgan rekvizitlarga o\'tkazing.',
  },
  PaymentStringKeys.backToHome: {
    'ru': 'Вернуться на главную',
    'kk': 'Басты бетке оралу',
    'ko': '홈으로 돌아가기',
    'en': 'Back to Home',
    'uz': 'Bosh sahifaga qaytish',
  },
  PaymentStringKeys.errorSelectMethod: {
    'ru': 'Выберите способ оплаты',
    'kk': 'Төлем тәсілін таңдаңыз',
    'ko': '결제 수단을 선택해 주세요',
    'en': 'Select a payment method',
    'uz': 'To\'lov usulini tanlang',
  },
  PaymentStringKeys.errorSelectBank: {
    'ru': 'Выберите банк для App Card оплаты',
    'kk': 'App Card төлемі үшін банкті таңдаңыз',
    'ko': '앱카드 결제 은행을 선택해 주세요',
    'en': 'Select a bank for App Card payment',
    'uz': 'App Card uchun bankni tanlang',
  },
  PaymentStringKeys.paymentCancelled: {
    'ru': 'Оплата отменена',
    'kk': 'Төлем тоқтатылды',
    'ko': '결제가 취소되었습니다',
    'en': 'Payment cancelled',
    'uz': 'To\'lov bekor qilindi',
  },
  PaymentStringKeys.paymentFailed: {
    'ru': 'Не удалось завершить оплату',
    'kk': 'Төлем аяқталмады',
    'ko': '결제에 실패했습니다',
    'en': 'Payment failed',
    'uz': 'To\'lov amalga oshmadi',
  },
  PaymentStringKeys.loadingSkladCheck: {
    'ru': 'Проверка наличия на складе…',
    'kk': 'Қоймада бар-жоғын тексеру…',
    'ko': '재고 확인 중…',
    'en': 'Checking warehouse availability…',
    'uz': 'Omborda mavjudligini tekshirish…',
  },
  PaymentStringKeys.soldOutTitle: {
    'ru': 'Изделие недоступно',
    'kk': 'Бұйым қолжетімсіз',
    'ko': '상품을 구매할 수 없습니다',
    'en': 'Item unavailable',
    'uz': 'Mahsulot mavjud emas',
  },
  PaymentStringKeys.soldOutMessage: {
    'ru':
        'Извините, это уникальное изделие только что было продано в розничном магазине. Выберите другой товар.',
    'kk':
        'Кешіріңіз, бұл бірегей бұйым дүкенде сатылып кетті. Басқа тауар таңдаңыз.',
    'ko': '죄송합니다. 이 제품은 방금 매장에서 판매되었습니다. 다른 상품을 선택해 주세요.',
    'en':
        'Sorry, this unique piece was just sold in a retail store. Please choose another item.',
    'uz':
        'Kechirasiz, bu noyob buyum do\'konda sotildi. Boshqa mahsulot tanlang.',
  },
  PaymentStringKeys.soldOutOk: {
    'ru': 'Понятно',
    'kk': 'Түсінікті',
    'ko': '확인',
    'en': 'OK',
    'uz': 'Tushundim',
  },
  PaymentStringKeys.loadingBankConfirm: {
    'ru': 'Обработка платежа банком…',
    'kk': 'Банк төлемін өңдеу…',
    'ko': '은행 결제 처리 중…',
    'en': 'Processing payment with the bank…',
    'uz': 'Bank to\'lovini qayta ishlash…',
  },
  PaymentStringKeys.tossMethodHint: {
    'ru':
        'Способ оплаты выбирается на следующем шаге в защищённом окне Toss Payments (карта, KakaoPay, перевод и др.).',
    'kk':
        'Төлем тәсілі Toss Payments қорғалған терезесінде таңдалады (карта, KakaoPay және т.б.).',
    'ko':
        '다음 단계의 Toss Payments 보안 창에서 결제 수단(카드, 카카오페이, 계좌이체 등)을 선택합니다.',
    'en':
        'On the next step, choose your payment method in the secure Toss Payments window (card, KakaoPay, transfer, etc.).',
    'uz':
        'To\'lov usuli keyingi bosqichda Toss Payments xavfsiz oynasida tanlanadi (karta, KakaoPay va boshqalar).',
  },
  PaymentStringKeys.payViaToss: {
    'ru': 'Оплатить через Toss Payments',
    'kk': 'Toss Payments арқылы төлеу',
    'ko': 'Toss Payments로 결제',
    'en': 'Pay with Toss Payments',
    'uz': 'Toss Payments orqali to\'lash',
  },
  PaymentStringKeys.tossPayButton: {
    'ru': 'Оплатить',
    'kk': 'Төлеу',
    'ko': '결제하기',
    'en': 'Pay',
    'uz': 'To\'lash',
  },
  PaymentStringKeys.tossLoadingWidgets: {
    'ru': 'Загрузка Toss…',
    'kk': 'Toss жүктелуде…',
    'ko': 'Toss 불러오는 중…',
    'en': 'Loading Toss…',
    'uz': 'Toss yuklanmoqda…',
  },
  PaymentStringKeys.tossInitFailedWeb: {
    'ru': 'Не удалось инициализировать Toss на Web.',
    'kk': 'Web-те Toss іске қосылмады.',
    'ko': '웹에서 Toss를 시작하지 못했습니다.',
    'en': 'Could not initialize Toss on the web.',
    'uz': 'Webda Toss ishga tushmadi.',
  },
  PaymentStringKeys.tossStartFailed: {
    'ru': 'Не удалось начать оплату',
    'kk': 'Төлемді бастау сәтсіз аяқталды',
    'ko': '결제를 시작하지 못했습니다',
    'en': 'Could not start payment',
    'uz': 'To\'lovni boshlab bo\'lmadi',
  },
  PaymentStringKeys.tossWidgetLoadFailed: {
    'ru':
        'Не удалось загрузить виджет Toss. Обновите страницу и попробуйте снова.',
    'kk': 'Toss виджеті жүктелмеді. Бетті жаңартып, қайталаңыз.',
    'ko': 'Toss 위젯을 불러오지 못했습니다. 페이지를 새로고침한 뒤 다시 시도해 주세요.',
    'en': 'Failed to load the Toss widget. Refresh the page and try again.',
    'uz':
        'Toss vidjeti yuklanmadi. Sahifani yangilab, qayta urinib ko\'ring.',
  },
  PaymentStringKeys.tossCancelledOrDeclined: {
    'ru': 'Оплата отменена или отклонена банком.',
    'kk': 'Төлем тоқтатылды немесе банк қабылдамады.',
    'ko': '결제가 취소되었거나 은행에서 거절되었습니다.',
    'en': 'Payment was cancelled or declined by the bank.',
    'uz': 'To\'lov bekor qilindi yoki bank rad etdi.',
  },
  PaymentStringKeys.tossIncompleteReturn: {
    'ru':
        'Неполные данные возврата от Toss. Обновите страницу или проверьте заказ в профиле.',
    'kk':
        'Toss қайтару деректері толық емес. Бетті жаңартып, профильде тапсырысты тексеріңіз.',
    'ko':
        'Toss 결제 결과가 불완전합니다. 페이지를 새로고침하거나 프로필에서 주문을 확인해 주세요.',
    'en':
        'Incomplete return data from Toss. Refresh the page or check orders in your profile.',
    'uz':
        'Tossdan to\'liq bo\'lmagan ma\'lumot. Sahifani yangilang yoki profilda buyurtmani tekshiring.',
  },
  PaymentStringKeys.tossConfirming: {
    'ru': 'Подтверждение оплаты…',
    'kk': 'Төлемді растау…',
    'ko': '결제 확인 중…',
    'en': 'Confirming payment…',
    'uz': 'To\'lov tasdiqlanmoqda…',
  },
  PaymentStringKeys.tossConfirmFailed: {
    'ru': 'Не удалось подтвердить оплату.',
    'kk': 'Төлемді растау сәтсіз аяқталды.',
    'ko': '결제를 확인하지 못했습니다.',
    'en': 'Could not confirm payment.',
    'uz': 'To\'lovni tasdiqlab bo\'lmadi.',
  },
  PaymentStringKeys.tossConfirmTimeout: {
    'ru': 'Таймаут подтверждения оплаты. Проверьте заказы в профиле.',
    'kk': 'Төлемді растаудан уақыт асып кетті. Профильде тапсырысты тексеріңіз.',
    'ko': '결제 확인 시간이 초과되었습니다. 프로필에서 주문을 확인해 주세요.',
    'en': 'Payment confirmation timed out. Check orders in your profile.',
    'uz': 'To\'lov tasdiqlash vaqti tugadi. Profilda buyurtmalarni tekshiring.',
  },
  PaymentStringKeys.tossConfirmError: {
    'ru': 'Ошибка подтверждения: {error}',
    'kk': 'Растау қатесі: {error}',
    'ko': '확인 오류: {error}',
    'en': 'Confirmation error: {error}',
    'uz': 'Tasdiqlash xatosi: {error}',
  },
  PaymentStringKeys.tossClientKeyMissing: {
    'ru': 'Toss Payments: не настроен client key (TossPaymentsConfig.tossClientKey).',
    'kk': 'Toss Payments: client key бапталмаған.',
    'ko': 'Toss Payments: client key가 설정되지 않았습니다.',
    'en': 'Toss Payments: client key is not configured.',
    'uz': 'Toss Payments: client key sozlanmagan.',
  },
  PaymentStringKeys.guestCustomer: {
    'ru': 'Гость',
    'kk': 'Қонақ',
    'ko': '게스트',
    'en': 'Guest',
    'uz': 'Mehmon',
  },
  PaymentStringKeys.alreadyPaidRecheck: {
    'ru': 'Я уже оплатил — проверить оплату',
    'kk': 'Төледім — төлемді тексеру',
    'ko': '이미 결제했습니다 — 확인',
    'en': 'I already paid — verify payment',
    'uz': 'To\'ladim — to\'lovni tekshirish',
  },
  PaymentStringKeys.reconcilingPayment: {
    'ru': 'Проверяем статус оплаты в Toss…',
    'kk': 'Toss-та төлем мәртебесін тексеру…',
    'ko': 'Toss 결제 상태 확인 중…',
    'en': 'Checking payment status with Toss…',
    'uz': 'Toss to\'lov holatini tekshirish…',
  },
};

String paymentTr(String key, String languageCode) {
  return paymentLocalizations[key]?[languageCode] ??
      paymentLocalizations[key]?['en'] ??
      key;
}

String paymentTrFormat(
  String key,
  String languageCode,
  Map<String, Object?> params,
) {
  return formatL10n(paymentTr(key, languageCode), params);
}

/// Номер счёта Hana Bank для безналичного перевода.
const hanaBankAccountNumber = '123-456789-01234';

const _paymentMonthShort = <String, List<String>>{
  'ru': [
    'янв',
    'фев',
    'мар',
    'апр',
    'май',
    'июн',
    'июл',
    'авг',
    'сен',
    'окт',
    'ноя',
    'дек',
  ],
  'kk': [
    'қаң',
    'ақп',
    'нау',
    'сәу',
    'мам',
    'мау',
    'шіл',
    'там',
    'қыр',
    'қаз',
    'қар',
    'жел',
  ],
  'ko': [
    '1월',
    '2월',
    '3월',
    '4월',
    '5월',
    '6월',
    '7월',
    '8월',
    '9월',
    '10월',
    '11월',
    '12월',
  ],
  'en': [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ],
  'uz': [
    'yan',
    'fev',
    'mar',
    'apr',
    'may',
    'iyn',
    'iyl',
    'avg',
    'sen',
    'okt',
    'noy',
    'dek',
  ],
};

String paymentFormatOrderDate(DateTime date, String languageCode) {
  final months = _paymentMonthShort[languageCode] ?? _paymentMonthShort['en']!;
  final month = months[(date.month - 1).clamp(0, 11)];
  return '${date.day} $month ${date.year}';
}
