import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/constants/nav_constants.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/seasonal_palette.dart';
import '../../../../core/theme/seasonal_theme_controller.dart';
import '../../../cart/presentation/pages/cart_screen.dart';
import '../../../catalog/presentation/pages/catalog_screen.dart';
import '../../../../shared/providers/cart_scope.dart';
import '../../../../shared/providers/catalog_scope.dart';
import '../../../favorites/presentation/pages/favorites_screen.dart';
import '../../../home/presentation/pages/home_screen.dart';
import '../../../profile/presentation/pages/profile_screen.dart';

/// Корневой экран с нижней навигацией из 5 вкладок.
class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _currentIndex = 0;

  Future<void> _showExitConfirmationDialog(BuildContext context) async {
    final l10n = context.l10n;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(
            l10n.exitAppDialogTitle,
            style: AppTypography.heading(fontSize: 20),
          ),
          content: Text(
            l10n.exitAppDialogMessage,
            style: AppTypography.productMeta().copyWith(fontSize: 14),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(l10n.exitAppCancel),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                SystemNavigator.pop();
              },
              child: Text(l10n.exitAppConfirm),
            ),
          ],
        );
      },
    );
  }

  Widget _navIcon(
    IconData icon, {
    required int index,
    required int cartCount,
  }) {
  if (index != NavConstants.cartTabIndex || cartCount <= 0) {
      return Icon(icon);
    }
    final label = cartCount > 99 ? '99+' : '$cartCount';
    return Badge(
      isLabelVisible: true,
      label: Text(
        label,
        style: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
      backgroundColor: const Color(0xFFE53935),
      child: Icon(icon),
    );
  }

  void _onRootBackInvoked(bool didPop) {
    if (didPop) return;

    if (_currentIndex != 0) {
      setState(() => _currentIndex = 0);
      return;
    }

    _showExitConfirmationDialog(context);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final tabLabels = [
      l10n.home,
      l10n.catalog,
      l10n.cart,
      l10n.favorites,
      l10n.profile,
    ];
    final screens = <Widget>[
      HomeScreen(
        onOpenCatalog: () => setState(() => _currentIndex = 1),
        onOpenProfile: () => setState(() => _currentIndex = 4),
      ),
      const CatalogScreen(),
      const CartScreen(),
      const FavoritesScreen(),
      const ProfileScreen(),
    ];

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) => _onRootBackInvoked(didPop),
      child: Scaffold(
        body: IndexedStack(
          index: _currentIndex,
          children: screens,
        ),
        bottomNavigationBar: Builder(
          builder: (context) {
            final cartCount = CartScope.of(context).itemCount;
            final newYear = SeasonalThemeScope.isNewYear(context);
            return Container(
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(
                color: newYear
                    ? SeasonalPalette.cardIceBorder
                    : const Color(0xFF2A2A2A),
                width: 0.5,
              ),
            ),
          ),
          child: BottomNavigationBar(
            currentIndex: _currentIndex,
            onTap: (index) {
              if (index == 1 && _currentIndex != 1) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (!mounted) return;
                  CatalogScope.of(context).pingBrowseUiSync();
                });
              }
              setState(() => _currentIndex = index);
            },
            items: [
              for (var index = 0; index < NavConstants.tabs.length; index++)
                BottomNavigationBarItem(
                  icon: _navIcon(
                    NavConstants.tabs[index].icon,
                    index: index,
                    cartCount: cartCount,
                  ),
                  activeIcon: _navIcon(
                    NavConstants.tabs[index].activeIcon,
                    index: index,
                    cartCount: cartCount,
                  ),
                  label: tabLabels[index],
                ),
            ],
          ),
        );
          },
        ),
      ),
    );
  }
}
