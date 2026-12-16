import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'core/constants/supabase_config.dart';
import 'core/services/app_update_service.dart';
import 'core/services/payment_service.dart';
import 'core/auth/mobile_oauth_deep_link_handler.dart';
import 'core/services/referral_link_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: SupabaseConfig.projectUrl,
    anonKey: SupabaseConfig.anonKey,
    authOptions: const FlutterAuthClientOptions(
      authFlowType: AuthFlowType.pkce,
      detectSessionInUri: true,
    ),
  ).timeout(
    const Duration(seconds: 10),
    onTimeout: () {
      throw TimeoutException(
        'Supabase: превышено время ожидания инициализации (10 с).',
      );
    },
  );

  PaymentService.configure();
  await ReferralLinkService.captureAndListen();
  await MobileOAuthDeepLinkHandler.install();
  ReferralLinkService.listenForSignIn();

  runApp(const JewelrySunlightApp());

  WidgetsBinding.instance.addPostFrameCallback((_) {
    AppUpdateService.checkForAndroidUpdate();
  });
}
