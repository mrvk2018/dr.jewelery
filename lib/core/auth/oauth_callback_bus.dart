import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../constants/supabase_config.dart';

/// Сигнал от mobile deep link во время активного [linkOAuthProvider].
class OAuthLinkWaitHandle {
  OAuthLinkWaitHandle({
    required this.sessionCompleter,
    required this.runSignInOAuthFallback,
  });

  final Completer<void> sessionCompleter;
  final Future<void> Function() runSignInOAuthFallback;

  var _identityFallbackStarted = false;

  Future<void> handleIdentityConflictFromDeepLink() async {
    if (_identityFallbackStarted) return;
    _identityFallbackStarted = true;
    await runSignInOAuthFallback();
  }

  void failWithOAuthError(String message, {String? code}) {
    if (sessionCompleter.isCompleted) return;
    sessionCompleter.completeError(
      AuthException(message, statusCode: code),
    );
  }
}

/// Мост между App Links и ожиданием OAuth в [CloudDatabaseService.linkOAuthProvider].
abstract final class OAuthCallbackBus {
  static OAuthLinkWaitHandle? _active;
  static final Set<String> _processedUriKeys = <String>{};

  static void beginSession(OAuthLinkWaitHandle handle) {
    _active = handle;
  }

  static void endSession() {
    _active = null;
  }

  static bool isOAuthLoginCallbackUri(Uri uri) {
    final scheme = uri.scheme.trim().toLowerCase();
    final host = uri.host.trim().toLowerCase();
    const expectedScheme = 'com.jewelrysunlight.jewelry_sunlight_store';
    if (scheme != expectedScheme) return false;
    return host == 'login-callback';
  }

  static String _dedupKey(Uri uri) {
    final code = uri.queryParameters['code']?.trim();
    if (code != null && code.isNotEmpty) {
      return 'code:$code';
    }
    return 'uri:${uri.toString()}';
  }

  static bool _signalsIdentityConflict(Map<String, String> qp) {
    final code = qp['error_code']?.toLowerCase() ?? '';
    if (code.contains('identity_already_exists') ||
        code.contains('identity_not_found')) {
      return true;
    }
    final description = qp['error_description']?.toLowerCase() ?? '';
    if (description.contains('identity_already_exists') ||
        description.contains('identity_not_found') ||
        description.contains('already exists')) {
      return true;
    }
    return false;
  }

  static bool _hasOAuthError(Map<String, String> qp) {
    return qp.containsKey('error') ||
        qp.containsKey('error_code') ||
        qp.containsKey('error_description');
  }

  static bool _hasAuthSuccessParams(Map<String, String> qp) {
    final code = qp['code']?.trim();
    if (code != null && code.isNotEmpty) return true;
    final access = qp['access_token']?.trim();
    if (access != null && access.isNotEmpty) return true;
    final refresh = qp['refresh_token']?.trim();
    return refresh != null && refresh.isNotEmpty;
  }

  /// Обработка `…://login-callback` с PKCE query (mobile).
  static Future<void> handleOAuthRedirectUri(Uri uri) async {
    if (!isOAuthLoginCallbackUri(uri)) return;

    final key = _dedupKey(uri);
    if (_processedUriKeys.contains(key)) return;
    _processedUriKeys.add(key);
    if (_processedUriKeys.length > 32) {
      _processedUriKeys.remove(_processedUriKeys.first);
    }

    final qp = uri.queryParameters;
    final active = _active;

    if (_signalsIdentityConflict(qp)) {
      if (active != null) {
        await active.handleIdentityConflictFromDeepLink();
      }
      return;
    }

    if (_hasOAuthError(qp)) {
      final message = qp['error_description']?.trim() ??
          qp['error']?.trim() ??
          qp['error_code']?.trim() ??
          'OAuth authorization failed';
      active?.failWithOAuthError(
        message,
        code: qp['error_code']?.trim(),
      );
      return;
    }

    if (_hasAuthSuccessParams(qp)) {
      try {
        await Supabase.instance.client.auth.getSessionFromUrl(uri);
      } catch (error, stackTrace) {
        debugPrint('OAuthCallbackBus.getSessionFromUrl failed: $error');
        debugPrint('$stackTrace');
        active?.failWithOAuthError(
          error is AuthException ? error.message : error.toString(),
        );
      }
      return;
    }

    // Совместимость: redirect без query — полагаемся на detectSessionInUri.
    if (active != null && uri.queryParameters.isEmpty) {
      debugPrint(
        'OAuthCallbackBus: login-callback without query '
        '(redirect=${SupabaseConfig.oauthRedirectUrl})',
      );
    }
  }
}