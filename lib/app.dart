import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/auth/oauth_web_session_recovery.dart';
import 'features/payment/application/toss_web_payment_return_handler.dart';

import 'core/constants/app_constants.dart';
import 'core/services/database_service.dart';
import 'core/services/referral_link_service.dart';
import 'core/services/onboarding_storage.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/seasonal_theme_controller.dart';
import 'features/onboarding/presentation/pages/onboarding_screen.dart';
import 'features/shell/presentation/pages/main_screen.dart';
import 'l10n/app_localizations.dart';
import 'features/cart/data/local_cart_service.dart';
import 'shared/providers/cart_controller.dart';
import 'shared/providers/cart_scope.dart';
import 'shared/providers/catalog_controller.dart';
import 'shared/providers/catalog_scope.dart';
import 'shared/providers/favorites_controller.dart';
import 'shared/providers/favorites_scope.dart';
import 'shared/providers/feedback_controller.dart';
import 'shared/providers/feedback_scope.dart';
import 'shared/providers/locale_provider.dart';
import 'shared/providers/profile_controller.dart';
import 'shared/providers/profile_scope.dart';

class JewelrySunlightApp extends StatefulWidget {
  const JewelrySunlightApp({super.key});

  @override
  State<JewelrySunlightApp> createState() => _JewelrySunlightAppState();
}

class _JewelrySunlightAppState extends State<JewelrySunlightApp> {
  CartController? _cartController;
  CatalogController? _catalogController;
  FeedbackController? _feedbackController;
  FavoritesController? _favoritesController;
  ProfileController? _profileController;
  LocaleProvider? _localeProvider;
  SeasonalThemeController? _seasonalThemeController;
  OnboardingStorage? _storage;
  bool _ready = false;
  String? _bootstrapError;
  bool _isBootstrapping = false;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    if (_isBootstrapping) return;
    _isBootstrapping = true;
    if (mounted) {
      setState(() => _bootstrapError = null);
    }

    _cartController?.dispose();
    _catalogController?.dispose();
    _feedbackController?.dispose();
    _favoritesController?.dispose();
    _profileController?.dispose();
    _localeProvider?.dispose();
    _seasonalThemeController?.dispose();

    try {
      final storage = await OnboardingStorage.create();
      final prefs = await SharedPreferences.getInstance();
      final localeProvider = LocaleProvider(storage);
      final DatabaseService database = DatabaseService.create();
      final seasonalThemeController =
          SeasonalThemeController(database: database, prefs: prefs);
      await seasonalThemeController.initialize();
      final catalogController = CatalogController(database);
      final feedbackController = FeedbackController(database);
      final localCart = await LocalCartService.create();
      final cartController = CartController(database, localCart: localCart);
      final favoritesController = FavoritesController(database);
      final profileController = ProfileController(database);

      if (kIsWeb) {
        await recoverSupabaseAuthSessionFromBrowserUrl();
      }

      ReferralLinkService.onApplied = () {
        unawaited(profileController.refreshWalletFromCloud());
      };
      await profileController.load().timeout(
        const Duration(seconds: 10),
        onTimeout: () {
          throw TimeoutException(
            'Сессия и профиль: превышено время ожидания (10 с). '
            'Проверьте подключение к интернету.',
          );
        },
      );
      await Future.wait<void>([
        catalogController.load(),
        feedbackController.load(),
        favoritesController.load(),
      ]);
      ReferralLinkService.bindSession(
        cart: cartController,
        database: database,
      );
      await cartController.load();
      await ReferralLinkService.applyPendingSellerPromoToCart();
      if (profileController.isAuthenticated) {
        await ReferralLinkService.applyPendingIfEligible();
        await ReferralLinkService.applyPendingSellerPromoIfEligible();
        await profileController.refreshWalletFromCloud();
        await cartController.syncBonusBalanceFromProfile();
        final sellerFromProfile =
            profileController.user.referredBySeller?.trim();
        if (sellerFromProfile != null && sellerFromProfile.isNotEmpty) {
          await cartController.syncSavedSellerPromo(sellerFromProfile);
        }
      }
      if (!mounted) return;
      setState(() {
        _storage = storage;
        _localeProvider = localeProvider;
        _catalogController = catalogController;
        _feedbackController = feedbackController;
        _cartController = cartController;
        _favoritesController = favoritesController;
        _profileController = profileController;
        _seasonalThemeController = seasonalThemeController;
        _ready = true;
        _bootstrapError = null;
      });
    } catch (error, stackTrace) {
      debugPrint('JewelrySunlightApp._bootstrap failed: $error');
      debugPrint('$stackTrace');
      if (!mounted) return;
      setState(() {
        _ready = false;
        _bootstrapError = error.toString();
      });
    } finally {
      _isBootstrapping = false;
    }
  }

  @override
  void dispose() {
    _cartController?.dispose();
    _catalogController?.dispose();
    _feedbackController?.dispose();
    _favoritesController?.dispose();
    _profileController?.dispose();
    _localeProvider?.dispose();
    _seasonalThemeController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready ||
        _storage == null ||
        _localeProvider == null ||
        _catalogController == null ||
        _feedbackController == null ||
        _cartController == null ||
        _favoritesController == null ||
        _profileController == null ||
        _seasonalThemeController == null) {
      return MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Center(
            child: _bootstrapError != null
                ? Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.cloud_off_outlined,
                          size: 48,
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Не удалось подключиться к серверу',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _bootstrapError!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 13),
                        ),
                        const SizedBox(height: 24),
                        FilledButton(
                          onPressed: _isBootstrapping ? null : _bootstrap,
                          child: const Text('Повторить'),
                        ),
                      ],
                    ),
                  )
                : const CircularProgressIndicator(),
          ),
        ),
      );
    }

    return SeasonalThemeScope(
      controller: _seasonalThemeController!,
      child: FeedbackScope(
        controller: _feedbackController!,
        child: CatalogScope(
          controller: _catalogController!,
          child: CartScope(
            controller: _cartController!,
            child: FavoritesScope(
              controller: _favoritesController!,
              child: ProfileScope(
                controller: _profileController!,
                child: LocaleScope(
                  provider: _localeProvider!,
                  child: ListenableBuilder(
                    listenable: Listenable.merge([
                      _localeProvider!,
                      _seasonalThemeController!,
                    ]),
                    builder: (context, _) {
                      final newYear =
                          _seasonalThemeController!.isNewYearThemeEnabled;
                      return MaterialApp(
                        title: AppConstants.appName,
                        debugShowCheckedModeBanner: false,
                        theme: AppTheme.forStorefront(newYearTheme: newYear),
                        locale: _localeProvider!.locale,
                        supportedLocales: AppLocalizations.supportedLocales,
                        localizationsDelegates:
                            AppLocalizations.localizationsDelegates,
                        home: _AppRootGate(
                          key: const ValueKey<String>('app-root-gate'),
                          storage: _storage!,
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AppRootGate extends StatefulWidget {
  const _AppRootGate({super.key, required this.storage});

  final OnboardingStorage storage;

  @override
  State<_AppRootGate> createState() => _AppRootGateState();
}

class _AppRootGateState extends State<_AppRootGate> {
  late bool _showOnboarding = !widget.storage.isOnboardingComplete;

  @override
  void initState() {
    super.initState();
    if (kIsWeb) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scheduleTossReturnHandling();
      });
    }
  }

  void _scheduleTossReturnHandling() {
    if (_showOnboarding) return;
    if (!mounted) return;
    unawaited(TossWebPaymentReturnHandler.tryCompleteFromUrl(context));
  }

  Future<void> _completeOnboarding() async {
    await widget.storage.completeOnboarding();
    if (!mounted) return;
    setState(() => _showOnboarding = false);
    if (kIsWeb) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scheduleTossReturnHandling();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_showOnboarding) {
      return OnboardingScreen(
        storage: widget.storage,
        onComplete: _completeOnboarding,
      );
    }
    return MainScreen(
      key: ValueKey<String>(LocaleScope.of(context).languageCode),
    );
  }
}
