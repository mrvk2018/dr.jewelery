/// 사업자등록증 · 결제 화면 법적 고지 (Toss Payments 심사).
///
/// UI-блоки оплаты/футера — **항상 한국어** для 심사 (см. [businessInfoBodyKo]).
/// Полные тексты модалок — ko + [termsBodyRu] / [privacyBodyRu] и en-варианты.
abstract final class MerchantLegalInfo {
  static const legalTradeName = '닥터 유벨리르카 (Dr. Juvelirka)';
  static const brandName = 'Jewelry Sunlight';
  static const representative = 'PAK ANDREI';
  static const businessRegistrationNumber = '727-09-01295';
  static const mailOrderRegistrationNumber = '제 2026-인천연수구-2463 호';
  static const privacyOfficer = 'PAK ANDREI';
  static const address = '인천광역시 연수구 함박로 81, 101호(연수동)';
  static const supportPhone = '010-2337-7069 / 010-2303-8257';
  static const supportEmail = 'support@jewelrysunlight.com';

  static const escrowNoticeKo =
      '본 상점은 고객님의 안전거래를 위해 토스페이먼츠의 구매안전(에스크로) 서비스를 이용하고 있습니다.';

  static const businessInfoExpansionTitleKo = '사업자 정보 확인';

  static const businessInfoBodyKo =
      '• 상호: $legalTradeName\n'
      '• 브랜드명: $brandName\n'
      '• 대표자 성명: $representative\n'
      '• 사업자등록번호: $businessRegistrationNumber\n'
      '• 통신판매업신고번호: $mailOrderRegistrationNumber\n'
      '• 사업장 소재지: $address\n'
      '• 고객센터: $supportPhone\n'
      '• 이메일: $supportEmail\n'
      '• 개인정보보호책임자: $privacyOfficer';

  static const businessInfoBodyRu =
      '• Наименование: $legalTradeName\n'
      '• Бренд: $brandName\n'
      '• Представитель: $representative\n'
      '• Рег. номер бизнеса: $businessRegistrationNumber\n'
      '• Номер 통신판매업: $mailOrderRegistrationNumber\n'
      '• Адрес: $address\n'
      '• Поддержка: $supportPhone\n'
      '• Email: $supportEmail\n'
      '• Ответственный за ПДн: $privacyOfficer';

  static const businessInfoBodyEn =
      '• Trade name: $legalTradeName\n'
      '• Brand: $brandName\n'
      '• Representative: $representative\n'
      '• Business registration: $businessRegistrationNumber\n'
      '• Mail-order sales report: $mailOrderRegistrationNumber\n'
      '• Address: $address\n'
      '• Customer service: $supportPhone\n'
      '• Email: $supportEmail\n'
      '• Privacy officer: $privacyOfficer';

  static const refundPolicyExpansionTitleKo = '환불 및 교환 정책 안내';

  static const refundPolicyKo =
      '전자상거래법에 의거하여 상품 수령 후 7일 이내에 교환 및 반품 신청이 가능합니다. '
      '단, 고객 맞춤 제작 상품(사이즈 주문 제작 등) 및 상품 태그 제거, 착용 흔적이 있는 경우 '
      '교환/반품이 제한될 수 있습니다. 단순 변심으로 인한 반품의 경우 왕복 배송비는 구매자가 부담합니다.';

  static const termsTitleKo = '이용약관';
  static const privacyTitleKo = '개인정보처리방침';
  static const shippingReturnTitleKo = '교환·반품 및 배송 안내';

  static const termsBodyKo =
      '제1조 (목적)\n'
      '본 이용약관은 $legalTradeName(이하 "회사")이 제공하는 Dr. Jewelry / Jewelry Sunlight '
      '모바일·웹 서비스(이하 "서비스")의 이용조건 및 절차를 규정합니다.\n\n'
      '제2조 (회원 및 주문)\n'
      '이용자는 서비스를 통해 주얼리 상품을 주문할 수 있으며, 결제 완료 시 구매계약이 성립합니다.\n\n'
      '제3조 (취소 및 환불)\n'
      '전자상거래법 및 관계 법령에 따라 수령 후 7일 이내 청약철회가 가능합니다. '
      '맞춤 제작·착용 흔적 등 법령상 청약철회 제한 사유가 있는 경우 예외로 합니다.\n\n'
      '제4조 (고객센터)\n'
      '문의: $supportPhone, $supportEmail';

  static const termsBodyRu =
      'Настоящее Пользовательское соглашение регулирует использование сервиса Dr. Jewelry / '
      'Jewelry Sunlight. Оформляя заказ и оплачивая его, вы заключаете договор купли-продажи. '
      'Возврат в течение 7 дней после получения в соответствии с законодательством Республики Корея, '
      'с учётом ограничений для изделий на заказ и товаров с признаками носки. '
      'Поддержка: $supportPhone, $supportEmail.';

  static const termsBodyEn =
      'These Terms govern Dr. Jewelry / Jewelry Sunlight mobile and web services. '
      'Payment completes the purchase contract. Returns within 7 days of delivery where permitted by law. '
      'Support: $supportPhone, $supportEmail.';

  static const privacyBodyKo =
      '1. 수집 항목: 이름, 이메일, 배송 주소, 주문 내역, 결제 관련 정보(토스페이먼츠 처리), '
      '기기 식별 정보, 서비스 이용 기록.\n'
      '2. 이용 목적: 주문·배송·고객상담, 결제 처리, 부정이용 방지.\n'
      '3. 보관 기간: 관련 법령에 따른 기간 또는 목적 달성 시까지.\n'
      '4. 제3자 제공: 결제대행(토스페이먼츠), 배송업체 등 서비스 제공에 필요한 범위.\n'
      '5. 개인정보보호책임자: $privacyOfficer ($supportEmail).';

  static const privacyBodyRu =
      'В соответствии с PIPA (Республика Корея) обрабатываются: имя, email, адрес доставки, '
      'история заказов, данные для оплаты (через Toss Payments). Данные передаются платёжным и '
      'логистическим партнёрам в необходимом объёме. Ответственный за ПДн: $privacyOfficer, $supportEmail.';

  static const privacyBodyEn =
      'Under PIPA we process name, email, shipping address, order history, and payment data via Toss Payments. '
      'Data is shared with payment and logistics partners as needed. Privacy officer: $privacyOfficer, $supportEmail.';

  static const shippingReturnBodyKo =
      '【배송 안내】\n'
      '• 결제 완료 후 1~3영업일 이내 출고합니다.\n'
      '• 택배 배송 소요: 약 1~2일 (지역·택배사 사정에 따라 달라질 수 있습니다).\n'
      '• 방문수령(인천/안산 매장)은 사전 연락 후 수령 가능합니다.\n\n'
      '【교환·반품】\n'
      '$refundPolicyKo';

  static const shippingReturnBodyRu =
      'Доставка: отгрузка в течение 1–3 рабочих дней после оплаты; курьер 1–2 дня. '
      'Возврат/обмен: в течение 7 дней после получения по закону о электронной коммерции Кореи; '
      'ограничения для изделий на заказ и при следax носки.';

  static const shippingReturnBodyEn =
      'Shipping: dispatch within 1–3 business days after payment; courier delivery about 1–2 days. '
      'Returns/exchanges within 7 days per Korean e-commerce law, subject to jewelry exclusions.';

  static const paymentTermsCheckboxLabelKo =
      '[필수] 구매 조건 및 결제 진행 동의';

  /// Компактные строки для футера (한국어, 심사 Toss).
  static List<String> compactFooterLinesKo() => [
        '상호: $legalTradeName | 대표: $representative',
        '사업자등록번호: $businessRegistrationNumber',
        '통신판매업신고번호: $mailOrderRegistrationNumber',
        '주소: $address',
        '고객센터: $supportPhone | $supportEmail',
        '개인정보보호책임자: $privacyOfficer',
        escrowNoticeKo,
      ];
}