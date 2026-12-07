import 'dart:html' as html;

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'oauth_redirect_to.dart';

const _authQueryKeys = {
  'code',
  'state',
  'access_token',
  'refresh_token',
  'error',
  'error_code',
  'error_description',
};

bool _querySignalsIdentityAlreadyExists(Map<String, String> qp) {
  final code = qp['error_code']?.toLowerCase() ?? '';
  if (code.contains('identity_already_exists')) return true;
  final description = qp['error_description']?.toLowerCase() ?? '';
  return description.contains('identity_already_exists');
}

void _stripAuthQueryFromBrowserUrl(Uri uri, Map<String, String> qp) {
  final cleanedQuery = Map<String, String>.from(qp)
    ..removeWhere((key, _) => _authQueryKeys.contains(key));
  if (cleanedQuery.length == qp.length) return;

  final cleaned = uri.replace(
    queryParameters: cleanedQuery.isEmpty ? const {} : cleanedQuery,
  );
  html.window.history.replaceState(null, '', cleaned.toString());
}

Future<void> _signInGoogleAfterIdentityConflict() async {
  final redirectTo = supabaseOAuthRedirectTo();
  debugPrint(
    'recoverSupabaseAuthSessionFromBrowserUrl: '
    'identity_already_exists — signInWithOAuth(google)',
  );
  await Supabase.instance.client.auth.signInWithOAuth(
    OAuthProvider.google,
    redirectTo: redirectTo,
    authScreenLaunchMode: LaunchMode.platformDefault,
  );
}

Future<void> recoverSupabaseAuthSessionFromBrowserUrl() async {
  final uri = Uri.parse(html.window.location.href);
  final qp = uri.queryParameters;

  final hasErrorParams = qp.containsKey('error') ||
      qp.containsKey('error_code') ||
      qp.containsKey('error_description');

  if (_querySignalsIdentityAlreadyExists(qp)) {
    _stripAuthQueryFromBrowserUrl(uri, qp);
    await _signInGoogleAfterIdentityConflict();
    return;
  }

  final hasAuth = qp.containsKey('code') ||
      qp.containsKey('access_token') ||
      qp.containsKey('refresh_token');

  if (!hasAuth) {
    if (hasErrorParams) {
      _stripAuthQueryFromBrowserUrl(uri, qp);
    }
    return;
  }

  try {
    await Supabase.instance.client.auth.getSessionFromUrl(uri);
  } catch (error, stackTrace) {
    debugPrint('recoverSupabaseAuthSessionFromBrowserUrl failed: $error');
    debugPrint('$stackTrace');
  }

  _stripAuthQueryFromBrowserUrl(uri, qp);
}