import 'dart:html' as html;

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _authQueryKeys = {
  'code',
  'state',
  'access_token',
  'refresh_token',
  'error',
  'error_description',
};

Future<void> recoverSupabaseAuthSessionFromBrowserUrl() async {
  final uri = Uri.parse(html.window.location.href);
  final qp = uri.queryParameters;
  final hasAuth = qp.containsKey('code') ||
      qp.containsKey('access_token') ||
      qp.containsKey('refresh_token');
  if (!hasAuth) return;

  try {
    await Supabase.instance.client.auth.getSessionFromUrl(uri);
  } catch (error, stackTrace) {
    debugPrint('recoverSupabaseAuthSessionFromBrowserUrl failed: $error');
    debugPrint('$stackTrace');
  }

  final cleanedQuery = Map<String, String>.from(qp)
    ..removeWhere((key, _) => _authQueryKeys.contains(key));
  if (cleanedQuery.length == qp.length) return;

  final cleaned = uri.replace(
    queryParameters: cleanedQuery.isEmpty ? const {} : cleanedQuery,
  );
  html.window.history.replaceState(null, '', cleaned.toString());
}