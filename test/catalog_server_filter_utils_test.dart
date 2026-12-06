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