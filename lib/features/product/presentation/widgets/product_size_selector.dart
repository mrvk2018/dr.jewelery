import 'package:flutter/material.dart';

import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/l10n/localized_text.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/models/product_item.dart';
import '../../../catalog/domain/models/catalog_constants.dart';

bool _categoryLooksLikeRing(String category) {
  final value = category.toLowerCase();
  return value == 'кольца' || value == 'кольцо' || value.contains('кольц');
}

bool _categoryLooksLikeBracelet(String category) {
  return category.toLowerCase().contains('браслет');
}

bool _categoryLooksLikeChain(String category) {
  final value = category.toLowerCase();
  return value == 'цепи' || value == 'цепь' || value.contains('цеп');
}

List<double> resolveProductSizes(ProductItem product) {
  final ring = _categoryLooksLikeRing(product.category);
  final bracelet = _categoryLooksLikeBracelet(product.category);
  final chain = _categoryLooksLikeChain(product.category);
  if (!ring && !bracelet && !chain) return const [];
  if (product.availableSizes.isNotEmpty) {
    return List<double>.from(product.availableSizes)..sort();
  }
  if (chain && !ring && !bracelet) {
    return List<double>.from(CatalogChainSizes.items);
  }
  return List<double>.from(CatalogRingSizes.items);
}

/// Размер по умолчанию для корзины/чекаута (один складской размер или первый из списка).
double? defaultSelectedProductSize(ProductItem product) {
  final sizes = resolveProductSizes(product);
  if (sizes.isEmpty) return null;
  return sizes.first;
}

String formatSizeLabel(double size) {
  return size % 1 == 0 ? size.toInt().toString() : size.toString();
}

/// Горизонтальный выбор размера украшения.
class ProductSizeSelector extends StatelessWidget {
  const ProductSizeSelector({
    super.key,
    required this.sizes,
    required this.selectedSize,
    required this.onSizeSelected,
    this.onSizeGuideTap,
  });

  final List<double> sizes;
  final double? selectedSize;
  final ValueChanged<double> onSizeSelected;
  final VoidCallback? onSizeGuideTap;

  @override
  Widget build(BuildContext context) {
    if (sizes.isEmpty) return const SizedBox.shrink();
    final lang = context.langCode;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          LocalizedText.productDetail('sizeHeading', languageCode: lang),
          style: AppTypography.heading(fontSize: 18),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 48,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: sizes.length,
            separatorBuilder: (context, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final size = sizes[index];
              final isSelected = selectedSize == size;

              return Material(
                color: isSelected
                    ? AppColors.accent.withValues(alpha: 0.15)
                    : AppColors.cardBackground,
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  onTap: () => onSizeSelected(size),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: 48,
                    height: 48,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isSelected ? AppColors.accent : AppColors.border,
                        width: isSelected ? 1.5 : 1,
                      ),
                    ),
                    child: Text(
                      formatSizeLabel(size),
                      style: AppTypography.caption(
                        fontWeight: FontWeight.w600,
                        color: isSelected
                            ? AppColors.primary
                            : AppColors.textPrimary,
                      ).copyWith(fontSize: 13),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        GestureDetector(
          onTap: onSizeGuideTap,
          child: Text(
            LocalizedText.productDetail('sizeGuideLink', languageCode: lang),
            style: AppTypography.caption(color: AppColors.accent).copyWith(
              fontSize: 12,
              decoration: TextDecoration.underline,
              decorationColor: AppColors.accent,
            ),
          ),
        ),
      ],
    );
  }
}
