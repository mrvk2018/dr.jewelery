import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/cart/application/cart_controller.dart';
import '../../shared/models/seller_item.dart';
import 'database_service.dart';

/// Сохраняет ?ref= из стартового URL и применяет его после входа.
class ReferralLinkService {
  static const pendingKey = 'pending_referral_code';
  static const pendingSellerPromoKey = 'pending_seller_promo_code';

  static StreamSubscription<Uri>? _linkSub;
  static StreamSubscription<AuthState>? _authSub;
  static void Function()? onApplied;

  static CartController? _cart;
  static DatabaseService? _database;

  static CartController? get cart => _cart;

  static void bindSession({
    required CartController cart,
    required DatabaseService database,
  }) {
    _cart = cart;
    _database = database;
  }

  static Future<void> captureAndListen() async {
    await _storeRef(kIsWeb ? Uri.base.queryParameters['ref'] : null);
    if (kIsWeb) {
      await _applyPendingSellerPromoToCartIfNeeded();
      return;
    }

    final links = AppLinks();
    try {
      final initial = await links.getInitialLink();
      await _storeRef(initial?.queryParameters['ref']);
    } catch (error, stackTrace) {
      debugPrint('ReferralLinkService initial link failed: $error');
      debugPrint('$stackTrace');
    }

    await _linkSub?.cancel();
    _linkSub = links.uriLinkStream.listen((uri) async {
      await _storeRef(uri.queryParameters['ref']);
      await applyPendingIfEligible();
      await applyPendingSellerPromoIfEligible();
    });
  }

  static void listenForSignIn() {
    _authSub ??= Supabase.instance.client.auth.onAuthStateChange.listen((
      state,
    ) {
      if (state.event != AuthChangeEvent.signedIn) return;
      unawaited(applyPendingIfEligible());
      unawaited(applyPendingSellerPromoIfEligible());
    });
  }

  static bool _isUserReferralCode(String normalized) {
    if (normalized.startsWith('DJ-')) return true;
    if (normalized.length == 8 && !normalized.startsWith('DJ-')) {
      return true;
    }
    return false;
  }

  static bool _isSellerPromoCode(String normalized) {
    if (normalized.startsWith('DJ-')) return false;
    return normalized.length == 6 &&
        RegExp(r'^[A-Z0-9]+$').hasMatch(normalized);
  }

  static Future<void> _storeRef(String? raw) async {
    final trimmed = raw?.trim() ?? '';
    if (trimmed.isEmpty) return;
    final normalized = trimmed.toUpperCase();
    final prefs = await SharedPreferences.getInstance();

    if (_isUserReferralCode(normalized)) {
      await prefs.setString(pendingKey, normalized);
      return;
    }

    if (_isSellerPromoCode(normalized)) {
      await prefs.setString(pendingSellerPromoKey, normalized);
      await _applyPendingSellerPromoToCartIfNeeded();
    }
  }

  static Future<void> applyPendingSellerPromoToCart() async {
    await _applyPendingSellerPromoToCartIfNeeded();
  }

  static Future<void> _applyPendingSellerPromoToCartIfNeeded() async {
    final cart = _cart;
    if (cart == null) return;
    final prefs = await SharedPreferences.getInstance();
    final code = prefs.getString(pendingSellerPromoKey)?.trim() ?? '';
    if (code.isEmpty) return;
    await cart.syncSavedSellerPromo(code);
  }

  static Future<bool> applyPendingIfEligible() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null || CloudDatabaseService.isAnonymousAuthUser(user)) {
      return false;
    }
    final prefs = await SharedPreferences.getInstance();
    final code = prefs.getString(pendingKey)?.trim() ?? '';
    if (code.isEmpty) return false;

    try {
      final result = await Supabase.instance.client.rpc(
        ProfileBonusRpc.applyUserReferralCode,
        params: {ProfileBonusRpc.userReferralCodeParam: code},
      );
      if (result is Map) {
        final error = result['error']?.toString();
        final ok = result['ok'] == true;
        if (ok ||
            error == 'already_referred' ||
            error == 'already_has_orders' ||
            error == 'invalid_code' ||
            error == 'self_referral') {
          await prefs.remove(pendingKey);
        }
        if (ok) onApplied?.call();
        return ok;
      }
    } catch (error, stackTrace) {
      debugPrint('ReferralLinkService.applyPendingIfEligible failed: $error');
      debugPrint('$stackTrace');
    }
    return false;
  }

  static Future<bool> applyPendingSellerPromoIfEligible() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null || CloudDatabaseService.isAnonymousAuthUser(user)) {
      return false;
    }
    final database = _database;
    final cart = _cart;
    if (database == null || cart == null) return false;

    final prefs = await SharedPreferences.getInstance();
    final stored =
        prefs.getString(pendingSellerPromoKey)?.trim().toUpperCase() ?? '';
    final code = SellerItem.normalizePromoCode(stored);
    if (code.isEmpty || !_isSellerPromoCode(code)) return false;

    try {
      final result = await database.applySellerReferralPromo(code);
      await cart.syncSavedSellerPromo(code);
      if (result.ok ||
          result.errorCode == 'invalid_code' ||
          result.alreadyReferred) {
        if (stored.isNotEmpty) {
          await prefs.remove(pendingSellerPromoKey);
        }
      }
      return result.ok;
    } catch (error, stackTrace) {
      debugPrint(
        'ReferralLinkService.applyPendingSellerPromoIfEligible failed: $error',
      );
      debugPrint('$stackTrace');
    }
    return false;
  }
}