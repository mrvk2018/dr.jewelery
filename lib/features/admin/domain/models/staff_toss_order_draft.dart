class StaffTossOrderDraft {
  const StaffTossOrderDraft({
    required this.id,
    required this.createdAt,
    required this.status,
    required this.calculatedAmount,
    this.productId,
    this.payload = const {},
  });

  final String id;
  final DateTime createdAt;
  final String status;
  final int calculatedAmount;
  final String? productId;
  final Map<String, dynamic> payload;

  String get customerName =>
      payload['customer_name']?.toString().trim() ?? '';

  String get customerPhone {
    final phone = payload['customer_phone']?.toString().trim() ?? '';
    if (phone.isNotEmpty) return phone;
    return payload['recipient_phone']?.toString().trim() ?? '';
  }

  String get productLabel {
    final name = payload['product_name']?.toString().trim();
    if (name != null && name.isNotEmpty) return name;
    final snap = payload['items_snapshot'];
    if (snap is List && snap.isNotEmpty) {
      final first = snap.first;
      if (first is Map) {
        final title = first['title']?.toString().trim();
        if (title != null && title.isNotEmpty) return title;
      }
    }
    return 'Заказ Toss';
  }

  factory StaffTossOrderDraft.fromRpc(Map<String, dynamic> json) {
    return StaffTossOrderDraft(
      id: json['id']?.toString() ?? '',
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'].toString())
          : DateTime.now(),
      status: json['status']?.toString() ?? '',
      calculatedAmount: (json['calculated_amount'] as num?)?.toInt() ?? 0,
      productId: json['product_id']?.toString(),
      payload: json['payload'] is Map
          ? Map<String, dynamic>.from(json['payload'] as Map)
          : const {},
    );
  }
}