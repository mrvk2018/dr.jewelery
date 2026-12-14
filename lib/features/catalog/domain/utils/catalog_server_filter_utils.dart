import '../models/catalog_constants.dart';

// Карта построена по снимку Supabase (2026-03-24, status=active):
// metal: «585 красное», «Золото(585)», «Серебро(925)»
// category: «Кольцо», «Серьги», «Подвеска», «Браслет (женский)», «Цепь», … (21 значение)

/// ILIKE по `products.category` для UI-чипсов.
List<String> categoryToIlikePatterns(Set<String> categories) {
  if (categories.isEmpty) return const [];

  final patterns = <String>{};
  for (final category in categories) {
    switch (category) {
      case CatalogCategories.rings:
        patterns.addAll([
          '%Кольц%',
          '%Обручальное%',
          '%Спаси и сохрани%',
          '%Печатк%',
          '%Перстен%',
        ]);
      case CatalogCategories.earrings:
        patterns.addAll([
          '%Серьг%',
          '%пусет%',
          '%пуссет%',
          '%Пуссет%',
          // DrJaw / старый sync: «Пусcеты» с Latin c (U+0063) между «с» и «е».
          '%пусcет%',
          '%гвозд%',
          '%Кафф%',
          '%Конго%',
          '%продёв%',
          '%продев%',
        ]);
      case CatalogCategories.pendants:
        patterns.addAll(['%Подвес%', '%Икона%', '%Кулон%']);
      case CatalogCategories.crosses:
        patterns.addAll(['%Крест%', '%Cross%']);
      case CatalogCategories.necklaces:
        patterns.addAll(['%Колье%', '%Necklace%']);
      case CatalogCategories.piercing:
        patterns.addAll(['%Пирсинг%', '%Piercing%']);
      case CatalogCategories.chains:
        patterns.addAll(['%Цеп%', '%Гайтан%']);
      case CatalogCategories.bracelets:
        patterns.addAll(['%Браслет%']);
      default:
        if (category.trim().isNotEmpty) {
          patterns.add('%${category.trim()}%');
        }
    }
  }
  return patterns.toList();
}

/// ILIKE по `products.category`, если выбран чип «Кольца»: не показывать явные серьги/цепи и т.п.
const List<String> catalogRingsExclusionCategoryIlikePatterns = [
  '%Серьг%',
  '%Подвес%',
  '%Браслет%',
  '%Цеп%',
  '%Гайтан%',
  '%Кафф%',
  '%Пуссет%',
  '%пусет%',
];

/// Префиксы `name->>ru/ko` для чипа «Подвески» (не ловить «с подвесной частью» у серёг).
const List<String> catalogPendantsNamePrefixPatterns = [
  'Подвес%',
  'Кулон%',
  'Икон%',
];

/// Исключения по `category` при фильтре «Подвески».
const List<String> catalogPendantsExclusionCategoryIlikePatterns = [
  '%Серьг%',
  '%Кольц%',
  '%Браслет%',
  '%Цеп%',
  '%Колье%',
  '%Брош%',
  '%Пирсинг%',
  '%Гайтан%',
  '%Крест%',
];

/// `%Кольц%` → `Кольц%` для поиска типа изделия в начале `name->>ru` / `name->>ko`.
String? categoryIlikePatternToNamePrefix(String pattern) {
  var core = pattern.trim();
  if (core.startsWith('%')) {
    core = core.substring(1);
  }
  if (core.endsWith('%')) {
    core = core.substring(0, core.length - 1);
  }
  if (core.isEmpty) return null;
  return '$core%';
}

/// ILIKE по `products.metal` — семейство (чип «Золото» / «Серебро» / «Платина»).
List<String> metalFamilyToIlikePatterns(Set<String> families) {
  if (families.isEmpty) return const [];

  final patterns = <String>{};
  for (final family in families) {
    switch (family) {
      case CatalogMetalFamilies.gold:
        // В БД нет Au/14K — только «Золото(585)» и «585 красное».
        patterns.addAll(['%золото%', '%585%', '%красн%']);
      case CatalogMetalFamilies.platinum:
        patterns.addAll(['%платин%', '%platinum%', '%Pt%', '%pt%']);
      case CatalogMetalFamilies.silver:
        patterns.addAll(['%серебр%', '%925%']);
    }
  }
  return patterns.toList();
}

/// ILIKE для точных чипсов металла (UI-лейблы ≠ значение колонки).
List<String> catalogMetalsToIlikePatterns(Set<String> metals) {
  if (metals.isEmpty) return const [];

  final patterns = <String>{};
  for (final metal in metals) {
    switch (metal) {
      case CatalogMetals.redGold:
        patterns.addAll(['%красн%', '%585%']);
      case CatalogMetals.yellowGold:
        patterns.addAll(['%жёлт%', '%желт%']);
      case CatalogMetals.whiteGold:
        patterns.addAll(['%золото%', '%бел%', '%585%']);
      case CatalogMetals.gold:
        patterns.addAll(['%золото%', '%585%', '%750%']);
      case CatalogMetals.silver:
        patterns.addAll(['%серебр%', '%925%']);
      case CatalogMetals.giltSilver:
        patterns.add('%позолоч%');
      case CatalogMetals.platinum:
        patterns.addAll(['%платин%', '%pt%']);
      default:
        if (metal.trim().isNotEmpty) {
          patterns.add('%${metal.trim()}%');
        }
    }
  }
  return patterns.toList();
}

/// Семейство + точные чипсы → один OR-блок `metal.ilike` в PostgREST.
@Deprecated('Use metalFacetLabelsToIlikePatterns from catalog_metal_facet_utils')
List<String> buildBrowseMetalIlikePatterns({
  required Set<String> families,
  required Set<String> exactMetals,
}) {
  return {
    ...metalFamilyToIlikePatterns(families),
    ...catalogMetalsToIlikePatterns(exactMetals),
  }.toList();
}
