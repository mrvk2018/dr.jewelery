import '../../../../core/l10n/profile_localizations.dart';

/// Статус заказа в системе.
enum OrderStatus {
  newOrder('Новый'),
  paid('Оплачен'),
  inTransit('В пути'),
  delivered('Доставлен');

  const OrderStatus(this.label);

  final String label;

  static OrderStatus fromSupabaseStatus(String? raw) {
    return switch (raw) {
      'delivered' => OrderStatus.delivered,
      'in_transit' => OrderStatus.inTransit,
      'paid' => OrderStatus.paid,
      _ => OrderStatus.newOrder,
    };
  }

  String localizedLabel(String languageCode) {
    final key = switch (this) {
      OrderStatus.newOrder => ProfileStringKeys.orderStatusNew,
      OrderStatus.paid => ProfileStringKeys.orderStatusPaid,
      OrderStatus.inTransit => ProfileStringKeys.orderStatusInTransit,
      OrderStatus.delivered => ProfileStringKeys.orderStatusDelivered,
    };
    return profileTr(key, languageCode);
  }
}

/// Позиция снимка заказа (`orders.items_snapshot`).
class OrderLineSnapshot {
  const OrderLineSnapshot({
    required this.id,
    required this.sku,
    required this.title,
    this.imageUrl,
    this.weightGrams,
    this.size,
    this.insert,
    this.metal,
    this.priceKrw = 0,
  });

  final String id;
  final String sku;
  final String title;
  final String? imageUrl;
  final double? weightGrams;
  final String? size;
  final String? insert;
  final String? metal;
  final int priceKrw;

  factory OrderLineSnapshot.fromJson(Map<String, dynamic> json) {
    return OrderLineSnapshot(
      id: json['id']?.toString() ?? '',
      sku: json['sku']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      imageUrl: json['image_url']?.toString(),
      weightGrams: (json['weight_grams'] as num?)?.toDouble(),
      size: json['size']?.toString(),
      insert: json['insert']?.toString(),
      metal: json['metal']?.toString(),
      priceKrw: (json['price_krw'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Модель заказа для истории и админ-панели.
class OrderItem {
  const OrderItem({
    required this.id,
    required this.productName,
    required this.amount,
    required this.status,
    required this.dateLabel,
    required this.customerName,
    this.shippingPostalCode = '',
    this.shippingRoadAddress = '',
    this.shippingDetailAddress = '',
    this.recipientName = '',
    this.recipientPhone = '',
    this.sellerCode = '',
    this.sellerName = '',
    this.deliveryMethod = '',
    this.customerPhone = '',
    this.paymentMethod = '',
    this.productsTotalKrw = 0,
    this.discountKrw = 0,
    this.bonusUsedKrw = 0,
    this.itemsSnapshot = const [],
    this.isPacked = false,
    this.packedAt,
    this.packedBy = '',
  });

  final String id;
  final String productName;
  final int amount;
  final OrderStatus status;
  final String dateLabel;
  final String customerName;
  final String shippingPostalCode;
  final String shippingRoadAddress;
  final String shippingDetailAddress;
  final String recipientName;
  final String recipientPhone;
  final String sellerCode;
  final String sellerName;
  final String deliveryMethod;
  final String customerPhone;
  final String paymentMethod;
  final int productsTotalKrw;
  final int discountKrw;
  final int bonusUsedKrw;
  final List<OrderLineSnapshot> itemsSnapshot;
  final bool isPacked;
  final DateTime? packedAt;
  final String packedBy;

  bool get hasSellerAttribution =>
      sellerCode.trim().isNotEmpty || sellerName.trim().isNotEmpty;

  /// Для админки и отчётов по продавцам.
  String get sellerAttributionLabel {
    final code = sellerCode.trim();
    final name = sellerName.trim();
    if (name.isNotEmpty && code.isNotEmpty) return '$name · $code';
    if (name.isNotEmpty) return name;
    if (code.isNotEmpty) return code;
    return '';
  }

  bool get hasShippingAddress =>
      shippingPostalCode.isNotEmpty ||
      shippingRoadAddress.isNotEmpty ||
      shippingDetailAddress.isNotEmpty;

  bool get isPickupDelivery {
    final method = deliveryMethod.trim().toLowerCase();
    if (method == 'pickup') return true;
    return !hasShippingAddress && method.isEmpty;
  }

  String get displayCustomerPhone {
    final phone = customerPhone.trim();
    if (phone.isNotEmpty) return phone;
    return recipientPhone.trim();
  }

  int get deliveryFeeKrw {
    if (isPickupDelivery) return 0;
    final products = productsTotalKrw > 0 ? productsTotalKrw : amount;
    return (amount - products + bonusUsedKrw).clamp(0, amount);
  }

  String get packedAtLabel {
    final at = packedAt;
    if (at == null) return '';
    return '${at.day.toString().padLeft(2, '0')}.'
        '${at.month.toString().padLeft(2, '0')}.'
        '${at.year} '
        '${at.hour.toString().padLeft(2, '0')}:'
        '${at.minute.toString().padLeft(2, '0')}';
  }

  /// Формат для буфера обмена (админ «Скопировать адрес»).
  String get formattedShippingAddressKr {
    final lines = <String>[
      if (recipientName.isNotEmpty) recipientName,
      if (recipientPhone.isNotEmpty) recipientPhone,
      if (shippingPostalCode.isNotEmpty) '($shippingPostalCode)',
      if (shippingRoadAddress.isNotEmpty) shippingRoadAddress,
      if (shippingDetailAddress.isNotEmpty) shippingDetailAddress,
    ];
    return lines.join('\n');
  }

  OrderItem copyWith({
    OrderStatus? status,
    bool? isPacked,
    DateTime? packedAt,
    String? packedBy,
  }) {
    return OrderItem(
      id: id,
      productName: productName,
      amount: amount,
      status: status ?? this.status,
      dateLabel: dateLabel,
      customerName: customerName,
      shippingPostalCode: shippingPostalCode,
      shippingRoadAddress: shippingRoadAddress,
      shippingDetailAddress: shippingDetailAddress,
      recipientName: recipientName,
      recipientPhone: recipientPhone,
      sellerCode: sellerCode,
      sellerName: sellerName,
      deliveryMethod: deliveryMethod,
      customerPhone: customerPhone,
      paymentMethod: paymentMethod,
      productsTotalKrw: productsTotalKrw,
      discountKrw: discountKrw,
      bonusUsedKrw: bonusUsedKrw,
      itemsSnapshot: itemsSnapshot,
      isPacked: isPacked ?? this.isPacked,
      packedAt: packedAt ?? this.packedAt,
      packedBy: packedBy ?? this.packedBy,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'productName': productName,
        'amount': amount,
        'status': status.name,
        'dateLabel': dateLabel,
        'customerName': customerName,
        'shippingPostalCode': shippingPostalCode,
        'shippingRoadAddress': shippingRoadAddress,
        'shippingDetailAddress': shippingDetailAddress,
        'recipientName': recipientName,
        'recipientPhone': recipientPhone,
        'sellerCode': sellerCode,
        'sellerName': sellerName,
      };

  factory OrderItem.fromJson(Map<String, dynamic> json) {
    final statusName = json['status'] as String? ?? OrderStatus.paid.name;
    return OrderItem(
      id: json['id'] as String,
      productName: json['productName'] as String,
      amount: json['amount'] as int,
      status: OrderStatus.values.firstWhere(
        (status) => status.name == statusName,
        orElse: () => OrderStatus.paid,
      ),
      dateLabel: json['dateLabel'] as String? ?? '',
      customerName: json['customerName'] as String? ?? '',
      shippingPostalCode: json['shippingPostalCode'] as String? ?? '',
      shippingRoadAddress: json['shippingRoadAddress'] as String? ?? '',
      shippingDetailAddress: json['shippingDetailAddress'] as String? ?? '',
      recipientName: json['recipientName'] as String? ?? '',
      recipientPhone: json['recipientPhone'] as String? ?? '',
      sellerCode: json['sellerCode'] as String? ?? '',
      sellerName: json['sellerName'] as String? ?? '',
    );
  }

  static List<OrderLineSnapshot> _parseItemsSnapshot(dynamic raw) {
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((e) => OrderLineSnapshot.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  factory OrderItem.fromSupabase(Map<String, dynamic> json) {
    final createdAt = json['created_at'] != null
        ? DateTime.parse(json['created_at'].toString())
        : DateTime.now();
    final dateStr = '${createdAt.day}.${createdAt.month}.${createdAt.year}';
    final statusRaw = json['status'] as String? ?? '';
    final packedAtRaw = json['packed_at'];
    return OrderItem(
      id: json['id'].toString(),
      productName: json['product_name'] as String? ?? 'Ювелирное изделие',
      amount: (json['amount'] as num? ?? 0).toInt(),
      status: OrderStatus.fromSupabaseStatus(statusRaw),
      dateLabel: dateStr,
      customerName: json['customer_name'] as String? ?? 'Покупатель',
      shippingPostalCode: json['shipping_postal_code'] as String? ?? '',
      shippingRoadAddress: json['shipping_road_address'] as String? ?? '',
      shippingDetailAddress: json['shipping_detail_address'] as String? ?? '',
      recipientName: json['recipient_name'] as String? ?? '',
      recipientPhone: json['recipient_phone'] as String? ?? '',
      sellerCode: json['seller_code'] as String? ?? '',
      sellerName: json['seller_name'] as String? ?? '',
      deliveryMethod: json['delivery_method'] as String? ?? '',
      customerPhone: json['customer_phone'] as String? ?? '',
      paymentMethod: json['payment_method'] as String? ?? '',
      productsTotalKrw: (json['products_total_krw'] as num?)?.toInt() ?? 0,
      discountKrw: (json['discount_krw'] as num?)?.toInt() ?? 0,
      bonusUsedKrw: (json['bonus_used_krw'] as num?)?.toInt() ?? 0,
      itemsSnapshot: _parseItemsSnapshot(json['items_snapshot']),
      isPacked: json['is_packed'] == true,
      packedAt: packedAtRaw != null
          ? DateTime.tryParse(packedAtRaw.toString())
          : null,
      packedBy: json['packed_by'] as String? ?? '',
    );
  }

  static String statusToSupabase(OrderStatus status) {
    return switch (status) {
      OrderStatus.delivered => 'delivered',
      OrderStatus.inTransit => 'in_transit',
      OrderStatus.paid => 'paid',
      OrderStatus.newOrder => 'new',
    };
  }

  /// Значения для админ-dropdown (после оплаты).
  static const adminFulfillmentStatuses = ['paid', 'in_transit', 'delivered'];

  String get adminStatusDropdownValue {
    final raw = statusToSupabase(status);
    if (adminFulfillmentStatuses.contains(raw)) return raw;
    return 'paid';
  }
}
