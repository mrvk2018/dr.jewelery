import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';

import 'oauth_callback_bus.dart';

/// PKCE OAuth return (`login-callback`) на Android/iOS (не Web).
abstract final class MobileOAuthDeepLinkHandler {
  static StreamSubscription<Uri>? _subscription;

  static Future<void> install() async {
    if (kIsWeb) return;

    final links = AppLinks();
    try {
      final initial = await links.getInitialLink();
      if (initial != null) {
        await _dispatch(initial);
      }
    } catch (error, stackTrace) {
      debugPrint('MobileOAuthDeepLinkHandler initial link failed: $error');
      debugPrint('$stackTrace');
    }

    await _subscription?.cancel();
    _subscription = links.uriLinkStream.listen((uri) {
      unawaited(_dispatch(uri));
    });
  }

  static Future<void> _dispatch(Uri uri) async {
    if (!OAuthCallbackBus.isOAuthLoginCallbackUri(uri)) return;
    await OAuthCallbackBus.handleOAuthRedirectUri(uri);
  }
}