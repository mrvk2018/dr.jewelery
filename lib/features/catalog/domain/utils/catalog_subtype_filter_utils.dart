import '../../../../core/constants/jewelry_category_subtypes.dart';
import '../models/catalog_constants.dart';

String _escapePostgrest(String value) =>
    value.replaceAll('\\', r'\\').replaceAll(',', r'\,');

/// ILIKE-паттерны по `name->>ru` / `name->>ko` для одного канонического подвида.
List<String> subtypeNameIlikePatterns(String canonicalSubtype) {
  final patterns = <String>{};
  for (final term in jewelrySubtypeAdvancedSearchTerms(canonicalSubtype)) {
    final t = term.trim();
    if (t.isEmpty) continue;
    patterns.add('%$t%');
  }
  final lower = canonicalSubtype.trim().toLowerCase();
  if (lower == 'пусеты') {
    patterns.add('%пусcет%');
  }
  return patterns.toList(growable: false);
}

/// OR-части `name->>ru` / `name->>ko` для набора подвидов.
List<String> subtypeNameOrFilterParts(Set<String> subtypes) {
  if (subtypes.isEmpty) return const [];
  final parts = <String>[];
  for (final subtype in subtypes) {
    for (final pattern in subtypeNameIlikePatterns(subtype)) {
      final escaped = _escapePostgrest(pattern);
      parts.add('name->>ru.ilike.$escaped');
      parts.add('name->>ko.ilike.$escaped');
    }
  }
  return parts;
}

const _ringMarkerCategory = '%Кольц%';
const _ringMarkerNameRu = 'Кольц%';
const _ringMarkerNameRuAlt = 'Обручаль%';
const _ringMarkerNameKo = 'Кольц%';
const _ringMarkerNameKoAlt = 'Обручаль%';

const _earringMarkerCategory = '%Серьг%';
const _earringMarkerNameRu = 'Серьг%';
const _earringMarkerNameKo = 'Серьг%';

String? ringSubtypePassOrFilter(Set<String> ringSubtypes) {
  if (ringSubtypes.isEmpty) return null;
  final subtypeParts = subtypeNameOrFilterParts(ringSubtypes);
  if (subtypeParts.isEmpty) return null;

  final ringMarkers = [
    'category.ilike.${_escapePostgrest(_ringMarkerCategory)}',
    'name->>ru.ilike.${_escapePostgrest(_ringMarkerNameRu)}',
    'name->>ru.ilike.${_escapePostgrest(_ringMarkerNameRuAlt)}',
    'name->>ko.ilike.${_escapePostgrest(_ringMarkerNameKo)}',
    'name->>ko.ilike.${_escapePostgrest(_ringMarkerNameKoAlt)}',
  ];
  final notRingMarkers = [
    'category.not.ilike.${_escapePostgrest(_ringMarkerCategory)}',
    'name->>ru.not.ilike.${_escapePostgrest(_ringMarkerNameRu)}',
    'name->>ru.not.ilike.${_escapePostgrest(_ringMarkerNameRuAlt)}',
    'name->>ko.not.ilike.${_escapePostgrest(_ringMarkerNameKo)}',
    'name->>ko.not.ilike.${_escapePostgrest(_ringMarkerNameKoAlt)}',
  ];

  return 'or('
      'and(or(${ringMarkers.join(',')}),or(${subtypeParts.join(',')})),'
      'and(${notRingMarkers.join(',')})'
      ')';
}

String? earringSubtypePassOrFilter(Set<String> earringSubtypes) {
  if (earringSubtypes.isEmpty) return null;
  final subtypeParts = subtypeNameOrFilterParts(earringSubtypes);
  if (subtypeParts.isEmpty) return null;

  final earringMarkers = [
    'category.ilike.${_escapePostgrest(_earringMarkerCategory)}',
    'name->>ru.ilike.${_escapePostgrest(_earringMarkerNameRu)}',
    'name->>ko.ilike.${_escapePostgrest(_earringMarkerNameKo)}',
    'name->>ru.ilike.%пуссет%',
    'name->>ru.ilike.%пусет%',
    'name->>ru.ilike.%пусcет%',
    'name->>ko.ilike.%пуссет%',
    'name->>ko.ilike.%пусет%',
    'name->>ko.ilike.%пусcет%',
    'name->>ru.ilike.%кафф%',
    'name->>ko.ilike.%кафф%',
    'name->>ru.ilike.%конго%',
    'name->>ko.ilike.%конго%',
    'name->>ru.ilike.%продёв%',
    'name->>ru.ilike.%продев%',
    'name->>ko.ilike.%продёв%',
    'name->>ko.ilike.%продев%',
    'name->>ru.ilike.%гвозд%',
    'name->>ko.ilike.%гвозд%',
  ];

  final notEarringMarkers = [
    'category.not.ilike.${_escapePostgrest(_earringMarkerCategory)}',
    'name->>ru.not.ilike.${_escapePostgrest(_earringMarkerNameRu)}',
    'name->>ko.not.ilike.${_escapePostgrest(_earringMarkerNameKo)}',
    'name->>ru.not.ilike.%пуссет%',
    'name->>ru.not.ilike.%пусет%',
    'name->>ru.not.ilike.%пусcет%',
    'name->>ko.not.ilike.%пуссет%',
    'name->>ko.not.ilike.%пусет%',
    'name->>ko.not.ilike.%пусcет%',
    'name->>ru.not.ilike.%кафф%',
    'name->>ko.not.ilike.%кафф%',
    'name->>ru.not.ilike.%конго%',
    'name->>ko.not.ilike.%конго%',
    'name->>ru.not.ilike.%продёв%',
    'name->>ru.not.ilike.%продев%',
    'name->>ko.not.ilike.%продёв%',
    'name->>ko.not.ilike.%продев%',
    'name->>ru.not.ilike.%гвозд%',
    'name->>ko.not.ilike.%гвозд%',
  ];

  return 'or('
      'and(or(${earringMarkers.join(',')}),or(${subtypeParts.join(',')})),'
      'and(${notEarringMarkers.join(',')})'
      ')';
}

CatalogFilterState catalogFilterStateClearSubtypesForCategories(
  CatalogFilterState state,
) {
  final cats = state.selectedCategories;
  var ring = state.selectedRingSubtypes;
  var ear = state.selectedEarringSubtypes;
  if (!cats.contains(CatalogCategories.rings)) {
    ring = {};
  }
  if (!cats.contains(CatalogCategories.earrings)) {
    ear = {};
  }
  if (identical(ring, state.selectedRingSubtypes) &&
      identical(ear, state.selectedEarringSubtypes)) {
    return state;
  }
  return state.copyWith(
    selectedRingSubtypes: ring,
    selectedEarringSubtypes: ear,
  );
}