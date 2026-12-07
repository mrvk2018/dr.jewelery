import 'package:flutter/foundation.dart';

import '../constants/supabase_config.dart';

/// Единый redirect URL для Supabase OAuth (Web base href без query).
String supabaseOAuthRedirectTo() {
  if (kIsWeb) {
    final returnUri = Uri.base.replace(
      queryParameters: const {},
      fragment: '',
    );
    var returnUrl = returnUri.toString();
    if (!returnUrl.endsWith('/')) {
      returnUrl = '$returnUrl/';
    }
    return returnUrl;
  }
  return SupabaseConfig.oauthRedirectUrl;
}