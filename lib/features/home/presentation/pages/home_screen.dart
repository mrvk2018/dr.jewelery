import 'package:flutter/material.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/seasonal_palette.dart';
import '../../../../core/theme/seasonal_theme_controller.dart';
import '../widgets/new_year_home_decor.dart';
import '../widgets/home_promo_banner.dart';
import '../widgets/home_recommended_grid.dart';
import '../widgets/home_stories_section.dart';
import '../../../../shared/providers/catalog_scope.dart';
import '../../../../shared/widgets/install_app_promo_card.dart';
import '../../../../shared/widgets/merchant_legal_widgets.dart';

/// Главный экран в стиле Dr. Jewelry: истории, баннер, рекомендации.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    this.onOpenCatalog,
    this.onOpenProfile,
  });

  final VoidCallback? onOpenCatalog;
  final VoidCallback? onOpenProfile;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _bootstrapCatalog());
  }

  Future<void> _bootstrapCatalog() async {
    if (!mounted) return;
    final catalog = CatalogScope.of(context);
    if (catalog.recommendedProducts.isEmpty && !catalog.homeIsLoading) {
      await catalog.refreshHomeFeed();
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final newYear = SeasonalThemeScope.isNewYear(context);

    return Scaffold(
      backgroundColor:
          newYear ? SeasonalPalette.storefrontGradientMid : AppColors.background,
      body: Stack(
        children: [
          if (newYear)
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: SeasonalPalette.storefrontBackground,
                ),
              ),
            ),
          SafeArea(
            child: CustomScrollView(
          controller: _scrollController,
          slivers: [
            SliverToBoxAdapter(
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  if (newYear) const NewYearHomeSnowOverlay(),
                  const _HomeHeader(),
                ],
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 16)),
            SliverToBoxAdapter(child: HomeStoriesSection()),
            const SliverToBoxAdapter(child: SizedBox(height: 12)),
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: InstallAppPromoCard(),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 20)),
            SliverToBoxAdapter(
              child: HomePromoBanner(
                onOpenProfile: widget.onOpenProfile,
                onOpenCatalog: widget.onOpenCatalog,
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
            SliverToBoxAdapter(child: HomeRecommendedTitle()),
            HomeRecommendedGrid(onOpenCatalog: widget.onOpenCatalog),
            const SliverToBoxAdapter(child: SizedBox(height: 8)),
            const SliverToBoxAdapter(child: MerchantLegalCompactFooter()),
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
          ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HomeHeader extends StatelessWidget {
  const _HomeHeader();

  @override
  Widget build(BuildContext context) {
    final newYear = SeasonalThemeScope.isNewYear(context);
    final titleColor =
        newYear ? SeasonalPalette.headingSapphire : AppColors.textPrimary;
    final subtitleColor =
        newYear ? SeasonalPalette.navBarInactive : AppColors.textSecondary;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppConstants.appName.toUpperCase(),
                  style: AppTypography.heading(
                    fontSize: 22,
                    color: titleColor,
                  ).copyWith(
                    letterSpacing: 2,
                  ),
                ),
                Text(
                  context.l10n.appTagline,
                  style: AppTypography.caption(color: subtitleColor)
                      .copyWith(fontSize: 12),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: () {},
            icon: const Icon(Icons.search_rounded),
            color: titleColor,
          ),
          IconButton(
            onPressed: () {},
            icon: const Icon(Icons.notifications_none_rounded),
            color: titleColor,
          ),
        ],
      ),
    );
  }
}