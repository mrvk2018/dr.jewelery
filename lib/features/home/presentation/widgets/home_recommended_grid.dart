import 'package:flutter/material.dart';

import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/l10n/catalog_ui_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/providers/catalog_scope.dart';
import '../../../catalog/presentation/widgets/catalog_product_grid.dart';
import 'product_card.dart';

/// Слайвер-сетка рекомендуемых товаров под промо-баннером.
class HomeRecommendedGrid extends StatelessWidget {
  const HomeRecommendedGrid({super.key, this.onOpenCatalog});

  static const maxHomeProducts = 16;

  final VoidCallback? onOpenCatalog;

  @override
  Widget build(BuildContext context) {
    final catalog = CatalogScope.of(context);
    final lang = context.langCode;

    return AnimatedBuilder(
      animation: catalog,
      builder: (context, _) {
        final items = catalog.recommendedProducts;
        final visibleCount = items.length > maxHomeProducts
            ? maxHomeProducts
            : items.length;

        if (catalog.homeIsLoading && items.isEmpty) {
          return const SliverFillRemaining(
            hasScrollBody: false,
            child: Center(child: CircularProgressIndicator()),
          );
        }

        if (items.isEmpty) {
          return SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: const Color(0xFFF9F9F9),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE0E0E0)),
                ),
                child: Text(
                  context.l10n.homeCollectionsComingSoon,
                  textAlign: TextAlign.center,
                  style: AppTypography.productMetaStyle.copyWith(fontSize: 14),
                ),
              ),
            ),
          );
        }

        return SliverMainAxisGroup(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverGrid(
                gridDelegate: ProductGridLayout.delegate,
                delegate: SliverChildBuilderDelegate(
                  (context, index) => ProductCard(product: items[index]),
                  childCount: visibleCount,
                ),
              ),
            ),
            if (onOpenCatalog != null)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: OutlinedButton(
                    onPressed: onOpenCatalog,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      foregroundColor: AppColors.primary,
                      side: const BorderSide(color: AppColors.border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      catalogUiTr(CatalogUiStringKeys.viewAllProducts, lang),
                      style: AppTypography.caption(fontWeight: FontWeight.w600)
                          .copyWith(fontSize: 14),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Заголовок секции «Рекомендуем для вас».
class HomeRecommendedTitle extends StatelessWidget {
  const HomeRecommendedTitle({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          context.l10n.homeRecommendedTitle,
          style: AppTypography.heading(fontSize: 22),
        ),
      ),
    );
  }
}
