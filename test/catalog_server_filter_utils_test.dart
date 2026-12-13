import 'package:flutter_test/flutter_test.dart';
import 'package:jewelry_sunlight_store/features/catalog/domain/models/catalog_constants.dart';
import 'package:jewelry_sunlight_store/features/catalog/domain/utils/catalog_server_filter_utils.dart';

void main() {
  test('rings chip includes Спаси и сохрани and ring subtypes', () {
    final patterns = categoryToIlikePatterns({CatalogCategories.rings});
    expect(patterns, contains('%Спаси и сохрани%'));
    expect(patterns, contains('%Обручальное%'));
    expect(patterns, contains('%Печатк%'));
    expect(patterns, contains('%Перстен%'));
  });

  test('necklaces and piercing chip patterns', () {
    final necklaces = categoryToIlikePatterns({CatalogCategories.necklaces});
    expect(necklaces, contains('%Колье%'));
    final piercing = categoryToIlikePatterns({CatalogCategories.piercing});
    expect(piercing, contains('%Пирсинг%'));
  });

  test('pendants chip excludes cross patterns', () {
    final pendants = categoryToIlikePatterns({CatalogCategories.pendants});
    expect(pendants, isNot(contains('%Крест%')));
    final crosses = categoryToIlikePatterns({CatalogCategories.crosses});
    expect(crosses, contains('%Крест%'));
  });

  test('categoryIlikePatternToNamePrefix strips wildcards for name start', () {
    expect(
      categoryIlikePatternToNamePrefix('%Кольц%'),
      'Кольц%',
    );
    expect(
      categoryIlikePatternToNamePrefix('%Спаси и сохрани%'),
      'Спаси и сохрани%',
    );
  });
}