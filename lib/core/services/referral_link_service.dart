import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'database_service.dart';

/// Сохраняет ?ref= из стартового URL и применяет его после входа.
class ReferralLinkService {
  static const pendingKey = 'pending_referral_code';

  static StreamSubscription<Uri>? _linkSub;
  static StreamSubscription<AuthState>? _authSub;
  static void Function()? onApplied;

  static Future<void> captureAndListen() async {
    await _storeRef(kIsWeb ? Uri.base.queryParameters['ref'] : null);
    if (kIsWeb) return;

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
    });
  }

  static void listenForSignIn() {
    _authSub ??= Supabase.instance.client.auth.onAuthStateChange.listen((
      state,
    ) {
      if (state.event != AuthChangeEvent.signedIn) return;
      unawaited(applyPendingIfEligible());
    });
  }

  static Future<void> _storeRef(String? raw) async {
    final code = raw?.trim() ?? '';
    if (code.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(pendingKey, code);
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
}
