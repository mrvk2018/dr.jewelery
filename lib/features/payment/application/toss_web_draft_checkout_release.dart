import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/services/database_service.dart';

/// Web PWA: снять резерв SKU после отмены/ошибки Toss по `order_drafts.id`.
Future<void> releaseWebTossDraftCheckoutReservations({
  required DatabaseService database,
  required String orderDraftId,
  String? failCode,
  String? failMessage,
}) async {
  final draftId = orderDraftId.trim();
  if (draftId.isEmpty) return;

  try {
    final client = Supabase.instance.client;
    final row = await client
        .from('order_drafts')
        .select('status, product_id, payload')
        .eq('id', draftId)
        .maybeSingle();

    if (row == null) return;

    final status = row['status']?.toString().trim() ?? '';
    if (status == 'confirmed' || status == 'fulfilled') {
      return;
    }

    final productIds = _productIdsFromDraftRow(row);
    if (productIds.isEmpty) return;

    if (status == 'pending') {
      try {
        final mergedPayload = _mergeClientTossFailIntoPayload(
          row['payload'],
          failCode: failCode,
          failMessage: failMessage,
        );
        final update = <String, dynamic>{'status': 'failed'};
        if (mergedPayload != null) {
          update['payload'] = mergedPayload;
        }
        await client
            .from('order_drafts')
            .update(update)
            .eq('id', draftId)
            .eq('status', 'pending');
      } catch (error, stackTrace) {
        debugPrint('[TossWebReturn] mark draft failed: $error');
        debugPrint('$stackTrace');
      }
    }

    for (final productId in productIds) {
      try {
        await database.releaseProductCheckout(productId);
      } catch (error, stackTrace) {
        debugPrint(
          '[TossWebReturn] releaseProductCheckout id=$productId: $error',
        );
        debugPrint('$stackTrace');
      }
    }
  } catch (error, stackTrace) {
    debugPrint('[TossWebReturn] release draft reservations: $error');
    debugPrint('$stackTrace');
  }
}

Map<String, dynamic>? _mergeClientTossFailIntoPayload(
  Object? rawPayload, {
  String? failCode,
  String? failMessage,
}) {
  final code = failCode?.trim() ?? '';
  final message = failMessage?.trim() ?? '';
  if (code.isEmpty && message.isEmpty) {
    return null;
  }

  final payload = rawPayload is Map
      ? Map<String, dynamic>.from(rawPayload)
      : <String, dynamic>{};

  final existingCode = payload['toss_fail_code']?.toString().trim() ?? '';
  if (existingCode.isNotEmpty) {
    return null;
  }

  if (code.isNotEmpty) {
    payload['toss_fail_code'] = code;
  }
  if (message.isNotEmpty) {
    payload['toss_fail_message'] = message;
  }
  payload['toss_fail_updated_at'] = DateTime.now().toUtc().toIso8601String();
  return payload;
}

List<String> _productIdsFromDraftRow(Map<String, dynamic> row) {
  final ids = <String>{};
  final payload = row['payload'];
  if (payload is Map) {
    final lineIds = payload['line_item_ids'];
    if (lineIds is List) {
      for (final raw in lineIds) {
        final id = raw?.toString().trim();
        if (id != null && id.isNotEmpty) ids.add(id);
      }
    }
  }
  if (ids.isNotEmpty) return ids.toList();

  final fallback = row['product_id']?.toString().trim();
  if (fallback != null && fallback.isNotEmpty) {
    return [fallback];
  }
  return const [];
}