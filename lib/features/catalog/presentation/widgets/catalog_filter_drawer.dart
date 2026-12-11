import 'package:flutter/material.dart';

import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/l10n/catalog_ui_localizations.dart';
import '../../../../core/l10n/localized_text.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/models/catalog_constants.dart';
import '../../domain/utils/catalog_metal_facet_utils.dart';
import '../../domain/utils/catalog_subtype_filter_utils.dart';
import 'catalog_sort_chips.dart';
import 'catalog_subtype_filter_section.dart';

/// Выдвижная панель фильтров каталога (EndDrawer).
class CatalogFilterDrawer extends StatelessWidget {
  const CatalogFilterDrawer({
    super.key,
    required this.draftFilters,
    required this.onDraftChanged,
    required this.onApply,
    required this.onReset,
    this.resultCount = 0,
    this.countReady = false,
  });

  final CatalogFilterState draftFilters;
  final ValueChanged<CatalogFilterState> onDraftChanged;
  final VoidCallback onApply;
  final VoidCallback onReset;
  final int resultCount;
  final bool countReady;

  @override
  Widget build(BuildContext context) {
    final lang = context.langCode;
    return Drawer(
      width: MediaQuery.sizeOf(context).width * 0.88,
      backgroundColor: AppColors.background,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _DrawerHeader(onReset: onReset),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                children: [
                  Text(
                    catalogUiTr(CatalogUiStringKeys.category, lang),
                    style: AppTypography.caption(
                      fontWeight: FontWeight.w600,
                    ).copyWith(fontSize: 15, color: AppColors.textPrimary),
                  ),
                  const SizedBox(height: 8),
                  _CategorySelector(
                    selectedCategories: draftFilters.selectedCategories,
                    onChanged: (categories) {
                      onDraftChanged(
                        catalogFilterStateClearSubtypesForCategories(
                          draftFilters.copyWith(
                            selectedCategories: categories,
                            selectedSizes: catalogSizesKeptForCategories(
                              draftFilters.selectedSizes,
                              categories,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  CatalogSubtypeFilterSections(
                    draftFilters: draftFilters,
                    onChanged: onDraftChanged,
                  ),
                  const SizedBox(height: 12),
                  CatalogSortChips(
                    browseSort: draftFilters.browseSort,
                    onChanged: (sort) => onDraftChanged(
                      draftFilters.copyWith(browseSort: sort),
                    ),
                  ),
                  const SizedBox(height: 8),
                  _FilterExpansionSection(
                    title: catalogUiTr(CatalogUiStringKeys.price, lang),
                    initiallyExpanded: true,
                    child: _PriceRangeFields(
                      minKrw: draftFilters.priceMinKrw,
                      maxKrw: draftFilters.priceMaxKrw,
                      onChanged: (minKrw, maxKrw) {
                        onDraftChanged(
                          draftFilters.copyWith(
                            priceMinKrw: minKrw,
                            priceMaxKrw: maxKrw,
                          ),
                        );
                      },
                    ),
                  ),
                  if (catalogSizeGridKind(draftFilters.selectedCategories) !=
                      CatalogSizeGridKind.hidden) ...[
                    const SizedBox(height: 8),
                    _FilterExpansionSection(
                      title: catalogUiTr(CatalogUiStringKeys.size, lang),
                      initiallyExpanded: true,
                      child: _SizeSelector(
                        categories: draftFilters.selectedCategories,
                        selectedSizes: draftFilters.selectedSizes,
                        onToggle: (size) {
                          final updated = Set<double>.from(
                            draftFilters.selectedSizes,
                          );
                          if (updated.any(
                            (item) => catalogSizeMatches(item, size),
                          )) {
                            updated.removeWhere(
                              (item) => catalogSizeMatches(item, size),
                            );
                          } else {
                            updated.add(size);
                          }
                          onDraftChanged(
                            draftFilters.copyWith(selectedSizes: updated),
                          );
                        },
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  _FilterExpansionSection(
                    title: catalogUiTr(CatalogUiStringKeys.metal, lang),
                    initiallyExpanded: true,
                    child: _OptionWrap(
                      options: CatalogMetals.items,
                      selected: draftFilters.selectedMetals,
                      onToggle: (value) {
                        final updated = toggleCatalogMetalFacet(
                          draftFilters.selectedMetals,
                          value,
                        );
                        onDraftChanged(
                          draftFilters.copyWith(selectedMetals: updated),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 8),
                  _FilterExpansionSection(
                    title: catalogUiTr(CatalogUiStringKeys.insert, lang),
                    initiallyExpanded: true,
                    child: _OptionWrap(
                      options: CatalogInserts.items,
                      selected: draftFilters.selectedInserts,
                      onToggle: (value) {
                        final updated = Set<String>.from(
                          draftFilters.selectedInserts,
                        );
                        if (updated.contains(value)) {
                          updated.remove(value);
                        } else {
                          updated.add(value);
                        }
                        onDraftChanged(
                          draftFilters.copyWith(selectedInserts: updated),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            _ApplyButtonBar(
              resultCount: resultCount,
              countReady: countReady,
              onApply: onApply,
            ),
          ],
        ),
      ),
    );
  }
}

class _DrawerHeader extends StatelessWidget {
  const _DrawerHeader({required this.onReset});

  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 0),
      child: Row(
        children: [
          Expanded(
            child: Text(
              catalogUiTr(CatalogUiStringKeys.filters, context.langCode),
              style: AppTypography.heading(fontSize: 22),
            ),
          ),
          TextButton(
            onPressed: onReset,
            child: Text(
              catalogUiTr(CatalogUiStringKeys.reset, context.langCode),
              style: AppTypography.caption(
                color: AppColors.accent,
                fontWeight: FontWeight.w600,
              ).copyWith(fontSize: 13),
            ),
          ),
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close_rounded),
            color: AppColors.textPrimary,
          ),
        ],
      ),
    );
  }
}

class _FilterExpansionSection extends StatelessWidget {
  const _FilterExpansionSection({
    required this.title,
    required this.child,
    this.initiallyExpanded = false,
  });

  final String title;
  final Widget child;
  final bool initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        initiallyExpanded: initiallyExpanded,
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: 8),
        title: Text(
          title,
          style: AppTypography.caption(
            fontWeight: FontWeight.w600,
          ).copyWith(fontSize: 15, color: AppColors.textPrimary),
        ),
        iconColor: AppColors.textPrimary,
        collapsedIconColor: AppColors.textSecondary,
        clipBehavior: Clip.none,
        children: [child],
      ),
    );
  }
}

class _CategorySelector extends StatelessWidget {
  const _CategorySelector({
    required this.selectedCategories,
    required this.onChanged,
  });

  final Set<String> selectedCategories;
  final ValueChanged<Set<String>> onChanged;

  @override
  Widget build(BuildContext context) {
    final lang = context.langCode;
    final allSelected = selectedCategories.isEmpty;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _FilterOptionChip(
          label: catalogUiTr(CatalogUiStringKeys.storeAll, lang),
          isSelected: allSelected,
          onTap: () => onChanged({}),
        ),
        for (final category in CatalogCategories.items)
          _FilterOptionChip(
            label: LocalizedText.attribute(category, languageCode: lang),
            isSelected: selectedCategories.contains(category),
            onTap: () {
              final next = Set<String>.from(selectedCategories);
              if (next.contains(category)) {
                next.remove(category);
              } else {
                next.add(category);
              }
              onChanged(next);
            },
          ),
      ],
    );
  }
}

class _SizeSelector extends StatelessWidget {
  const _SizeSelector({
    required this.categories,
    required this.selectedSizes,
    required this.onToggle,
  });

  final Set<String> categories;
  final Set<double> selectedSizes;
  final ValueChanged<double> onToggle;

  @override
  Widget build(BuildContext context) {
    final lang = context.langCode;
    final kind = catalogSizeGridKind(categories);
    if (kind == CatalogSizeGridKind.both) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SizeGroup(
            label:
                '${LocalizedText.attribute(CatalogCategories.rings, languageCode: lang)} / ${LocalizedText.attribute(CatalogCategories.bracelets, languageCode: lang)}',
            sizes: CatalogRingSizes.items,
            selectedSizes: selectedSizes,
            onToggle: onToggle,
          ),
          const SizedBox(height: 12),
          _SizeGroup(
            label: LocalizedText.attribute(
              CatalogCategories.chains,
              languageCode: lang,
            ),
            sizes: CatalogChainSizes.items,
            selectedSizes: selectedSizes,
            onToggle: onToggle,
          ),
        ],
      );
    }
    final sizes = catalogSizesForKind(kind);
    return _SizeGroup(
      label: null,
      sizes: sizes,
      selectedSizes: selectedSizes,
      onToggle: onToggle,
    );
  }
}

class _SizeGroup extends StatelessWidget {
  const _SizeGroup({
    required this.label,
    required this.sizes,
    required this.selectedSizes,
    required this.onToggle,
  });

  final String? label;
  final List<double> sizes;
  final Set<double> selectedSizes;
  final ValueChanged<double> onToggle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null) ...[
          Text(
            label!,
            style: AppTypography.caption(color: AppColors.textSecondary)
                .copyWith(fontSize: 12),
          ),
          const SizedBox(height: 8),
        ],
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final size in sizes)
              _SizeChip(
                size: size,
                isSelected: selectedSizes.any(
                  (item) => catalogSizeMatches(item, size),
                ),
                onTap: () => onToggle(size),
              ),
          ],
        ),
      ],
    );
  }
}

class _SizeChip extends StatelessWidget {
  const _SizeChip({
    required this.size,
    required this.isSelected,
    required this.onTap,
  });

  final double size;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = size % 1 == 0 ? size.toInt().toString() : '$size';
    return Material(
      color: isSelected ? AppColors.primary : AppColors.cardBackground,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          width: 48,
          height: 48,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isSelected ? AppColors.primary : AppColors.border,
            ),
          ),
          child: Text(
            label,
            style: AppTypography.caption(
              color: isSelected
                  ? AppColors.textOnPrimary
                  : AppColors.textPrimary,
              fontWeight: FontWeight.w600,
            ).copyWith(fontSize: 13),
          ),
        ),
      ),
    );
  }
}

class _OptionWrap extends StatelessWidget {
  const _OptionWrap({
    required this.options,
    required this.selected,
    required this.onToggle,
  });

  final List<String> options;
  final Set<String> selected;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final option in options)
          _FilterOptionChip(
            label: LocalizedText.attribute(
              option,
              languageCode: context.langCode,
            ),
            isSelected: selected.contains(option),
            onTap: () => onToggle(option),
          ),
      ],
    );
  }
}

class _FilterOptionChip extends StatelessWidget {
  const _FilterOptionChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isSelected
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
              color: isSelected ? AppColors.accent : AppColors.border,
            ),
          ),
          child: Text(
            label,
            style: AppTypography.caption(
              color: isSelected ? AppColors.primary : AppColors.textPrimary,
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            ).copyWith(fontSize: 13),
          ),
        ),
      ),
    );
  }
}

class _PriceRangeFields extends StatefulWidget {
  const _PriceRangeFields({
    required this.minKrw,
    required this.maxKrw,
    required this.onChanged,
  });

  final int minKrw;
  final int maxKrw;
  final void Function(int minKrw, int maxKrw) onChanged;

  @override
  State<_PriceRangeFields> createState() => _PriceRangeFieldsState();
}

class _PriceRangeFieldsState extends State<_PriceRangeFields> {
  late final TextEditingController _minController;
  late final TextEditingController _maxController;

  @override
  void initState() {
    super.initState();
    _minController = TextEditingController(
      text: _formatPrice(widget.minKrw),
    );
    _maxController = TextEditingController(
      text: _formatPrice(widget.maxKrw),
    );
  }

  @override
  void didUpdateWidget(covariant _PriceRangeFields oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.minKrw != widget.minKrw) {
      _minController.text = _formatPrice(widget.minKrw);
    }
    if (oldWidget.maxKrw != widget.maxKrw) {
      _maxController.text = _formatPrice(widget.maxKrw);
    }
  }

  @override
  void dispose() {
    _minController.dispose();
    _maxController.dispose();
    super.dispose();
  }

  String _formatPrice(int value) {
    if (value <= CatalogDesktopFilterBounds.priceMinKrw) return '';
    return '$value';
  }

  int _parsePrice(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^\d]'), '');
    if (digits.isEmpty) return CatalogDesktopFilterBounds.priceMinKrw;
    return int.tryParse(digits) ?? CatalogDesktopFilterBounds.priceMinKrw;
  }

  void _emit() {
    var minKrw = _parsePrice(_minController.text);
    var maxKrw = _parsePrice(_maxController.text);
    if (maxKrw == CatalogDesktopFilterBounds.priceMinKrw) {
      maxKrw = CatalogDesktopFilterBounds.priceMaxKrw;
    }
    if (minKrw > maxKrw) {
      final swap = minKrw;
      minKrw = maxKrw;
      maxKrw = swap;
    }
    widget.onChanged(minKrw, maxKrw);
  }

  InputDecoration _priceDecoration(String label, {String? hint}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      floatingLabelBehavior: FloatingLabelBehavior.always,
      isDense: false,
      contentPadding: const EdgeInsets.fromLTRB(12, 22, 12, 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.langCode;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: TextField(
              controller: _minController,
              keyboardType: TextInputType.number,
              onChanged: (_) => _emit(),
              decoration: _priceDecoration(
                catalogUiTr(CatalogUiStringKeys.priceFrom, lang),
                hint: '0',
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: _maxController,
              keyboardType: TextInputType.number,
              onChanged: (_) => _emit(),
              decoration: _priceDecoration(
                catalogUiTr(CatalogUiStringKeys.priceTo, lang),
                hint: catalogUiTr(CatalogUiStringKeys.anyPrice, lang),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ApplyButtonBar extends StatelessWidget {
  const _ApplyButtonBar({
    required this.resultCount,
    required this.countReady,
    required this.onApply,
  });

  final int resultCount;
  final bool countReady;
  final VoidCallback onApply;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: const BoxDecoration(
        color: AppColors.background,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SizedBox(
        height: 48,
        width: double.infinity,
        child: ElevatedButton(
          onPressed: onApply,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: AppColors.textOnPrimary,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            textStyle: AppTypography.caption(
              color: AppColors.textOnPrimary,
              fontWeight: FontWeight.w700,
            ).copyWith(fontSize: 15),
          ),
          child: Text(
            countReady
                ? catalogUiTrFormat(
                    CatalogUiStringKeys.showResultsCount,
                    context.langCode,
                    {'count': resultCount},
                  )
                : catalogUiTr(
                    CatalogUiStringKeys.showResults,
                    context.langCode,
                  ),
          ),
        ),
      ),
    );
  }
}
