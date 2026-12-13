import 'package:flutter/material.dart';

import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/l10n/localized_text.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/models/catalog_constants.dart';

/// Горизонтальная лента категорий каталога (multi-select).
class CatalogCategoryChips extends StatelessWidget {
  const CatalogCategoryChips({
    super.key,
    required this.selectedCategories,
    required this.onCategoryToggle,
  });

  final Set<String> selectedCategories;
  final ValueChanged<String> onCategoryToggle;

  static const _categoryIcons = {
    CatalogCategories.rings: Icons.diamond_outlined,
    CatalogCategories.earrings: Icons.blur_circular_outlined,
    CatalogCategories.chains: Icons.link_rounded,
    CatalogCategories.pendants: Icons.favorite_border_rounded,
    CatalogCategories.crosses: Icons.church_outlined,
    CatalogCategories.necklaces: Icons.linear_scale_rounded,
    CatalogCategories.piercing: Icons.push_pin_outlined,
    CatalogCategories.bracelets: Icons.watch_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final currentLang = context.langCode;

    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: CatalogCategories.items.length,
        separatorBuilder: (context, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final category = CatalogCategories.items[index];
          final isSelected = selectedCategories.contains(category);
          final icon = _categoryIcons[category] ?? Icons.category_outlined;

          return _CategoryChip(
            label: LocalizedText.attribute(
              category,
              languageCode: currentLang,
            ),
            icon: icon,
            isSelected: isSelected,
            onTap: () => onCategoryToggle(category),
          );
        },
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isSelected ? AppColors.primary : AppColors.background,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: isSelected ? AppColors.primary : AppColors.border,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 16,
                color: isSelected ? AppColors.accent : AppColors.textSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: AppTypography.caption(
                  color: isSelected
                      ? AppColors.textOnPrimary
                      : AppColors.textPrimary,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                ).copyWith(fontSize: 13),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
