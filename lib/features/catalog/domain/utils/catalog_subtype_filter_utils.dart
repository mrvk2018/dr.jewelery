import '../../../../core/constants/jewelry_category_subtypes.dart';
import '../models/catalog_constants.dart';

String _escapePostgrest(String value) =>
    value.replaceAll('\\', r'\\').replaceAll(',', r'\,');

/// Значение ILIKE для PostgREST `column.ilike.<value>` (пробелы в кавычках).
String _postgrestIlikeValue(String pattern) {
  final escaped = _escapePostgrest(pattern);
  if (RegExp(r'[ ,\(\)]').hasMatch(escaped)) {
    return '"$escaped"';
  }
  return escaped;
}

String _postgrestIlikeClause(String column, String pattern) =>
    '$column.ilike.${_postgrestIlikeValue(pattern)}';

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

/// OR-части для набора подвидов (name + description).
List<String> subtypeNameOrFilterParts(Set<String> subtypes) {
  if (subtypes.isEmpty) return const [];
  final parts = <String>[];
  for (final subtype in subtypes) {
    for (final pattern in subtypeNameIlikePatterns(subtype)) {
      parts.add(_postgrestIlikeClause('name->>ru', pattern));
      parts.add(_postgrestIlikeClause('name->>ko', pattern));
      parts.add(_postgrestIlikeClause('description->>ru', pattern));
      parts.add(_postgrestIlikeClause('description->>ko', pattern));
    }
    final lower = subtype.trim().toLowerCase();
    if (lower == 'декоративное') {
      parts.add(_postgrestIlikeClause('category', '%кольц%'));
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

/// Тело для [PostgrestFilterBuilder.or] (без внешнего `or(...)`).
String? ringSubtypePassOrFilter(
  Set<String> ringSubtypes, {
  bool allowNonRingPassThrough = true,
}) {
  if (ringSubtypes.isEmpty) return null;
  final subtypeParts = subtypeNameOrFilterParts(ringSubtypes);
  if (subtypeParts.isEmpty) return null;

  final ringMarkers = [
    _postgrestIlikeClause('category', _ringMarkerCategory),
    _postgrestIlikeClause('name->>ru', _ringMarkerNameRu),
    _postgrestIlikeClause('name->>ru', _ringMarkerNameRuAlt),
    _postgrestIlikeClause('name->>ko', _ringMarkerNameKo),
    _postgrestIlikeClause('name->>ko', _ringMarkerNameKoAlt),
  ];
  final ringWithSubtype =
      'and(or(${ringMarkers.join(',')}),or(${subtypeParts.join(',')}))';

  if (!allowNonRingPassThrough) {
    return ringWithSubtype;
  }

  final notRingMarkers = [
    'category.not.ilike.${_postgrestIlikeValue(_ringMarkerCategory)}',
    'name->>ru.not.ilike.${_postgrestIlikeValue(_ringMarkerNameRu)}',
    'name->>ru.not.ilike.${_postgrestIlikeValue(_ringMarkerNameRuAlt)}',
    'name->>ko.not.ilike.${_postgrestIlikeValue(_ringMarkerNameKo)}',
    'name->>ko.not.ilike.${_postgrestIlikeValue(_ringMarkerNameKoAlt)}',
  ];

  return '$ringWithSubtype,and(${notRingMarkers.join(',')})';
}

/// Тело для [PostgrestFilterBuilder.or] (без внешнего `or(...)`).
String? earringSubtypePassOrFilter(
  Set<String> earringSubtypes, {
  bool allowNonEarringPassThrough = true,
}) {
  if (earringSubtypes.isEmpty) return null;
  final subtypeParts = subtypeNameOrFilterParts(earringSubtypes);
  if (subtypeParts.isEmpty) return null;

  final earringMarkers = [
    _postgrestIlikeClause('category', _earringMarkerCategory),
    _postgrestIlikeClause('name->>ru', _earringMarkerNameRu),
    _postgrestIlikeClause('name->>ko', _earringMarkerNameKo),
    _postgrestIlikeClause('name->>ru', '%пуссет%'),
    _postgrestIlikeClause('name->>ru', '%пусет%'),
    _postgrestIlikeClause('name->>ru', '%пусcет%'),
    _postgrestIlikeClause('name->>ko', '%пуссет%'),
    _postgrestIlikeClause('name->>ko', '%пусет%'),
    _postgrestIlikeClause('name->>ko', '%пусcет%'),
    _postgrestIlikeClause('name->>ru', '%кафф%'),
    _postgrestIlikeClause('name->>ko', '%кафф%'),
    _postgrestIlikeClause('name->>ru', '%конго%'),
    _postgrestIlikeClause('name->>ko', '%конго%'),
    _postgrestIlikeClause('name->>ru', '%продёв%'),
    _postgrestIlikeClause('name->>ru', '%продев%'),
    _postgrestIlikeClause('name->>ko', '%продёв%'),
    _postgrestIlikeClause('name->>ko', '%продев%'),
    _postgrestIlikeClause('name->>ru', '%гвозд%'),
    _postgrestIlikeClause('name->>ko', '%гвозд%'),
  ];

  final earringWithSubtype =
      'and(or(${earringMarkers.join(',')}),or(${subtypeParts.join(',')}))';

  if (!allowNonEarringPassThrough) {
    return earringWithSubtype;
  }

  final notEarringMarkers = [
    'category.not.ilike.${_postgrestIlikeValue(_earringMarkerCategory)}',
    'name->>ru.not.ilike.${_postgrestIlikeValue(_earringMarkerNameRu)}',
    'name->>ko.not.ilike.${_postgrestIlikeValue(_earringMarkerNameKo)}',
    'name->>ru.not.ilike.${_postgrestIlikeValue('%пуссет%')}',
    'name->>ru.not.ilike.${_postgrestIlikeValue('%пусет%')}',
    'name->>ru.not.ilike.${_postgrestIlikeValue('%пусcет%')}',
    'name->>ko.not.ilike.${_postgrestIlikeValue('%пуссет%')}',
    'name->>ko.not.ilike.${_postgrestIlikeValue('%пусет%')}',
    'name->>ko.not.ilike.${_postgrestIlikeValue('%пусcет%')}',
    'name->>ru.not.ilike.${_postgrestIlikeValue('%кафф%')}',
    'name->>ko.not.ilike.${_postgrestIlikeValue('%кафф%')}',
    'name->>ru.not.ilike.${_postgrestIlikeValue('%конго%')}',
    'name->>ko.not.ilike.${_postgrestIlikeValue('%конго%')}',
    'name->>ru.not.ilike.${_postgrestIlikeValue('%продёв%')}',
    'name->>ru.not.ilike.${_postgrestIlikeValue('%продев%')}',
    'name->>ko.not.ilike.${_postgrestIlikeValue('%продёв%')}',
    'name->>ko.not.ilike.${_postgrestIlikeValue('%продев%')}',
    'name->>ru.not.ilike.${_postgrestIlikeValue('%гвозд%')}',
    'name->>ko.not.ilike.${_postgrestIlikeValue('%гвозд%')}',
  ];

  return '$earringWithSubtype,and(${notEarringMarkers.join(',')})';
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