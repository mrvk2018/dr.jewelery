import 'package:flutter/material.dart';

import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/l10n/catalog_ui_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/models/catalog_constants.dart';

class CatalogSortChips extends StatelessWidget {
  const CatalogSortChips({
    super.key,
    required this.browseSort,
    required this.onChanged,
  });

  final CatalogBrowseSort browseSort;
  final ValueChanged<CatalogBrowseSort> onChanged;

  @override
  Widget build(BuildContext context) {
    final lang = context.langCode;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          catalogUiTr(CatalogUiStringKeys.sort, lang),
          style: AppTypography.caption(fontWeight: FontWeight.w600)
              .copyWith(fontSize: 15, color: AppColors.textPrimary),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _SortChip(
              label: catalogUiTr(CatalogUiStringKeys.sortDefault, lang),
              selected: browseSort == CatalogBrowseSort.defaultMixed,
              onTap: () => onChanged(CatalogBrowseSort.defaultMixed),
            ),
            _SortChip(
              label: catalogUiTr(CatalogUiStringKeys.sortPriceAsc, lang),
              selected: browseSort == CatalogBrowseSort.priceAsc,
              onTap: () => onChanged(CatalogBrowseSort.priceAsc),
            ),
            _SortChip(
              label: catalogUiTr(CatalogUiStringKeys.sortPriceDesc, lang),
              selected: browseSort == CatalogBrowseSort.priceDesc,
              onTap: () => onChanged(CatalogBrowseSort.priceDesc),
            ),
          ],
        ),
      ],
    );
  }
}

class _SortChip extends StatelessWidget {
  const _SortChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? AppColors.accent.withValues(alpha: 0.15)
          : AppColors.cardBackground,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? AppColors.accent : AppColors.border,
            ),
          ),
          child: Text(
            label,
            style: AppTypography.caption(
              color: selected ? AppColors.primary : AppColors.textPrimary,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            ).copyWith(fontSize: 13),
          ),
        ),
      ),
    );
  }
}