import 'package:flutter/material.dart';

import '../../../../core/constants/jewelry_category_subtypes.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/l10n/catalog_ui_localizations.dart';
import '../../../../core/l10n/localized_text.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/models/catalog_constants.dart';

class CatalogSubtypeFilterSections extends StatelessWidget {
  const CatalogSubtypeFilterSections({
    super.key,
    required this.draftFilters,
    required this.onChanged,
  });

  final CatalogFilterState draftFilters;
  final ValueChanged<CatalogFilterState> onChanged;

  @override
  Widget build(BuildContext context) {
    final lang = context.langCode;
    final cats = draftFilters.selectedCategories;
    final showRings = cats.contains(CatalogCategories.rings);
    final showEarrings = cats.contains(CatalogCategories.earrings);

    if (!showRings && !showEarrings) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showRings) ...[
          const SizedBox(height: 12),
          Text(
            catalogUiTr(CatalogUiStringKeys.ringSubtypeSection, lang),
            style: AppTypography.caption(fontWeight: FontWeight.w600)
                .copyWith(fontSize: 15),
          ),
          const SizedBox(height: 8),
          _SubtypeChips(
            options: kJewelryCategorySubtypes['Кольцо']!,
            selected: draftFilters.selectedRingSubtypes,
            languageCode: lang,
            onToggle: (subtype) {
              final next = Set<String>.from(draftFilters.selectedRingSubtypes);
              if (next.contains(subtype)) {
                next.remove(subtype);
              } else {
                next.add(subtype);
              }
              onChanged(draftFilters.copyWith(selectedRingSubtypes: next));
            },
          ),
        ],
        if (showEarrings) ...[
          const SizedBox(height: 12),
          Text(
            catalogUiTr(CatalogUiStringKeys.earringSubtypeSection, lang),
            style: AppTypography.caption(fontWeight: FontWeight.w600)
                .copyWith(fontSize: 15),
          ),
          const SizedBox(height: 8),
          _SubtypeChips(
            options: kJewelryCategorySubtypes['Серьги']!,
            selected: draftFilters.selectedEarringSubtypes,
            languageCode: lang,
            onToggle: (subtype) {
              final next =
                  Set<String>.from(draftFilters.selectedEarringSubtypes);
              if (next.contains(subtype)) {
                next.remove(subtype);
              } else {
                next.add(subtype);
              }
              onChanged(draftFilters.copyWith(selectedEarringSubtypes: next));
            },
          ),
        ],
      ],
    );
  }
}

class _SubtypeChips extends StatelessWidget {
  const _SubtypeChips({
    required this.options,
    required this.selected,
    required this.languageCode,
    required this.onToggle,
  });

  final List<String> options;
  final Set<String> selected;
  final String languageCode;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final subtype in options)
          FilterChip(
            label: Text(
              LocalizedText.attribute(subtype, languageCode: languageCode),
            ),
            selected: selected.contains(subtype),
            onSelected: (_) => onToggle(subtype),
          ),
      ],
    );
  }
}