import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class CustomerSupportContact {
  const CustomerSupportContact({
    required this.isAdminFallback,
    this.sellerName,
    this.promoCode,
    this.phone,
    this.messengerContact,
  });

  final bool isAdminFallback;
  final String? sellerName;
  final String? promoCode;
  final String? phone;
  final String? messengerContact;

  String? get primaryDialable {
    final messenger = messengerContact?.trim();
    if (messenger != null && messenger.isNotEmpty) return messenger;
    return phone?.trim();
  }
}

class CustomerSupportContactService {
  CustomerSupportContactService({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  static const _adminFallback = CustomerSupportContact(
    isAdminFallback: true,
    sellerName: 'Администратор',
    promoCode: 'ADMIN',
    phone: '010-2303-8257 / 010-2337-7069',
  );

  Future<CustomerSupportContact> loadForCurrentUser() async {
    try {
      final response = await _client.rpc('get_customer_support_contact');
      final map = _asMap(response);
      if (map == null) return _adminFallback;
      return _fromJson(map);
    } catch (error, stackTrace) {
      debugPrint('get_customer_support_contact failed: $error');
      debugPrint('$stackTrace');
      return _adminFallback;
    }
  }

  CustomerSupportContact _fromJson(Map<String, dynamic> json) {
    final isAdmin = json['is_admin_fallback'] == true;
    return CustomerSupportContact(
      isAdminFallback: isAdmin,
      sellerName: json['seller_name']?.toString(),
      promoCode: json['promo_code']?.toString(),
      phone: json['phone']?.toString(),
      messengerContact: json['messenger_contact']?.toString(),
    );
  }

  Map<String, dynamic>? _asMap(dynamic response) {
    if (response is Map<String, dynamic>) return response;
    if (response is Map) return Map<String, dynamic>.from(response);
    return null;
  }
}