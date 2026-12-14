import '../../catalog/domain/models/catalog_constants.dart';

/// Параметры серверного запроса подборки «Истории» на главной.
class HomeStoryCatalogQuery {
  const HomeStoryCatalogQuery({
    this.categories,
    this.metals,
    this.searchQuery,
    this.categoryIlikePatterns = const [],
    this.metalIlikePatterns = const [],
    this.minDiscountPercent,
    this.orderIdDescending = false,
  });

  final List<String>? categories;
  final List<String>? metals;
  final String? searchQuery;
  final List<String> categoryIlikePatterns;
  final List<String> metalIlikePatterns;
  final int? minDiscountPercent;
  final bool orderIdDescending;

  static HomeStoryCatalogQuery forStoryKey(String? filterKey) {
    switch (filterKey) {
      case 'discounts':
        return const HomeStoryCatalogQuery(minDiscountPercent: 1);
      case 'rings':
        return const HomeStoryCatalogQuery(
          categories: [CatalogCategories.rings],
          categoryIlikePatterns: [
            '%Кольц%',
            '%Обручальное%',
            '%Спаси и сохрани%',
            '%Печатк%',
            '%Перстен%',
          ],
        );
      case 'new':
        return const HomeStoryCatalogQuery(orderIdDescending: true);
      case 'earrings':
        return const HomeStoryCatalogQuery(
          categoryIlikePatterns: ['%Серьг%'],
        );
      case 'chains':
        return const HomeStoryCatalogQuery(
          categories: [CatalogCategories.chains],
          categoryIlikePatterns: ['%Цеп%', '%Chain%', '%Гайтан%'],
        );
      case 'gold':
        return const HomeStoryCatalogQuery(
          metalIlikePatterns: ['%золото%', '%585%', '%красн%'],
        );
      case 'silver':
        return const HomeStoryCatalogQuery(
          metalIlikePatterns: ['%серебр%', '%925%'],
        );
      case 'giltSilver':
        return const HomeStoryCatalogQuery(
          metalIlikePatterns: ['%позолоч%'],
        );
      case 'gifts':
        return const HomeStoryCatalogQuery(searchQuery: 'подар');
      case 'all':
      default:
        return const HomeStoryCatalogQuery();
    }
  }
}
