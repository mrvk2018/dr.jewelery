import '../../core/l10n/localized_text.dart';
import '../../core/utils/product_gallery_urls.dart';

export '../../core/utils/won_format.dart';

/// Демонстрационная модель ювелирного изделия с мультиязычными полями.
class ProductItem {
  /// Максимум кадров в витрине (совпадает с sync: .webp … _3.webp).
  static const int maxGalleryImages = 4;

  /// Расширение файлов в Supabase Storage после складского sync (WebP).
  static const storageImageExtension = '.webp';

  const ProductItem({
    required this.id,
    required this.sku,
    required this.stockQuantity,
    required this.name,
    required this.description,
    required this.metal,
    required this.salePrice,
    required this.oldPrice,
    required this.discountPercent,
    required this.category,
    required this.insert,
    this.notes,
    this.iconIndex = 0,
    this.availableSizes = const [],
    this.sizeText,
    this.imageUrl,
    this.images = const [],
    this.weightGrams,
    this.catalogStatus = 'active',
  });

  final String id;
  /// Артикул / штрихкод кассовой системы (ключ синхронизации POS).
  final String sku;
  /// Текущий остаток на складе / в кассе.
  final int stockQuantity;
  /// Полные названия на ru/kk/ko/en/uz — не пословный перевод.
  final Map<String, String> name;
  /// Полные описания на ru/kk/ko/en/uz.
  final Map<String, String> description;
  final String metal;
  final int salePrice;
  final int oldPrice;
  final int discountPercent;
  final String category;
  final String insert;
  final String? notes;
  final int iconIndex;
  final List<double> availableSizes;
  /// Подпись диапазона (18-20) с админки / Supabase `size_text`.
  final String? sizeText;
  /// Публичный URL главного фото (legacy / первый кадр из [images]).
  final String? imageUrl;
  /// До 4 публичных URL фото в Supabase Storage (колонка `images` text[]).
  final List<String> images;
  /// Вес изделия (граммы).
  final double? weightGrams;

  /// Статус витрины Supabase: `active` | `reserved` | `sold` | `hidden`.
  final String catalogStatus;

  bool get isOutOfStock => stockQuantity <= 0;

  bool get isCatalogPurchasable =>
      catalogStatus.trim().toLowerCase() == 'active';

  Map<String, String> get nameTranslations => name;
  Map<String, String> get descriptionTranslations => description;

  String localizedName(String languageCode) =>
      LocalizedText.resolveProductName(
        values: name,
        languageCode: languageCode,
        category: category,
        metal: metal,
        sku: sku,
      );

  String localizedDescription(String languageCode) =>
      LocalizedText.resolve(description, languageCode: languageCode);

  Map<String, dynamic> toJson() => {
        'id': id,
        'sku': sku,
        'stockQuantity': stockQuantity,
        'name': name,
        'description': description,
        'metal': metal,
        'salePrice': salePrice,
        'oldPrice': oldPrice,
        'discountPercent': discountPercent,
        'category': category,
        'insert': insert,
        if (notes != null && notes!.trim().isNotEmpty) 'notes': notes,
        'iconIndex': iconIndex,
        'availableSizes': availableSizes,
        if (sizeText != null && sizeText!.trim().isNotEmpty) 'sizeText': sizeText,
        if (imageUrl != null) 'imageUrl': imageUrl,
        if (images.isNotEmpty) 'images': images,
        if (weightGrams != null) 'weightGrams': weightGrams,
        'catalogStatus': catalogStatus,
      };

  /// URL в Storage с `.webp` или legacy `.jpg` (до повторного sync).
  static bool isProductStorageImageUrl(String url) {
    final lower = url.trim().toLowerCase();
    return lower.contains('.webp') || lower.contains('.jpg');
  }

  static String? _storagePathStem(String path) {
    final lower = path.toLowerCase();
    if (lower.endsWith('.webp')) {
      return path.substring(0, path.length - 5);
    }
    if (lower.endsWith('.jpg')) {
      return path.substring(0, path.length - 4);
    }
    return null;
  }

  /// Кадры в Storage: `{sku}.webp` … `{sku}_3.webp` (+ общий `?v=`).
  static List<String> storageGalleryUrlsFromBase(String baseUrl) {
    final trimmed = baseUrl.trim();
    if (trimmed.isEmpty) return const [];
    if (!isProductStorageImageUrl(trimmed)) return [trimmed];

    var path = trimmed;
    var query = '';
    final queryIndex = trimmed.indexOf('?');
    if (queryIndex >= 0) {
      path = trimmed.substring(0, queryIndex);
      query = trimmed.substring(queryIndex);
    }

    final stem = _storagePathStem(path);
    if (stem == null) return [trimmed];

    const suffixes = ['', '_1', '_2', '_3'];
    return suffixes
        .map((suffix) => '$stem$suffix$storageImageExtension$query')
        .take(maxGalleryImages)
        .toList();
  }

  factory ProductItem.fromJson(Map<String, dynamic> json) {
    final id = json['id']?.toString() ?? '';
    final mergedGallery = productGalleryImageUrlsFromClientJson(json);
    final String? imageUrl;
    final List<String> images;
    if (mergedGallery.isNotEmpty) {
      images = mergedGallery;
      imageUrl = mergedGallery.first;
    } else {
      final legacyImageUrl =
          json['imageUrl'] as String? ?? json['image_url'] as String?;
      final trimmed = legacyImageUrl?.trim();
      if (trimmed != null &&
          trimmed.isNotEmpty &&
          isProductStorageImageUrl(trimmed)) {
        images = storageGalleryUrlsFromBase(trimmed);
        imageUrl = trimmed;
      } else if (trimmed != null && trimmed.isNotEmpty) {
        images = [trimmed];
        imageUrl = trimmed;
      } else {
        images = const [];
        imageUrl = null;
      }
    }

    return ProductItem(
      id: id,
      sku: json['sku'] as String? ?? 'DJ-${id.padLeft(4, '0')}',
      stockQuantity: (json['stockQuantity'] as num?)?.toInt() ?? 8,
      name: _localizedMapFromJson(json['name']),
      description: _localizedMapFromJson(json['description']),
      metal: json['metal'] as String? ?? '',
      salePrice: (json['salePrice'] as num?)?.toInt() ?? 0,
      oldPrice: (json['oldPrice'] as num?)?.toInt() ?? 0,
      discountPercent: (json['discountPercent'] as num?)?.toInt() ?? 0,
      category: json['category'] as String? ?? '',
      insert: json['insert'] as String? ?? '',
      notes: _optionalNotes(json['notes']),
      iconIndex: json['iconIndex'] as int? ?? 0,
      availableSizes: (json['availableSizes'] as List<dynamic>? ?? const [])
          .map((size) => double.tryParse(size.toString()) ?? 0.0)
          .where((size) => size > 0.0)
          .toList(),
      sizeText: json['sizeText']?.toString().trim().isNotEmpty == true
          ? json['sizeText'].toString().trim()
          : json['size_text']?.toString().trim(),
      imageUrl: imageUrl,
      images: images,
      weightGrams: (json['weightGrams'] as num?)?.toDouble() ??
          (json['weight'] as num?)?.toDouble(),
      catalogStatus: json['catalogStatus'] as String? ??
          json['status'] as String? ??
          'active',
    );
  }

  static String? _optionalNotes(Object? raw) {
    final text = raw?.toString().trim() ?? '';
    if (text.isEmpty) return null;
    return text;
  }

  static Map<String, String> _localizedMapFromJson(Object? raw) {
    if (raw is! Map) return const {};
    return raw.map(
      (key, value) => MapEntry(key.toString(), value?.toString() ?? ''),
    );
  }

  ProductItem copyWith({
    String? id,
    String? sku,
    int? stockQuantity,
    Map<String, String>? name,
    Map<String, String>? description,
    String? metal,
    int? salePrice,
    int? oldPrice,
    int? discountPercent,
    String? category,
    String? insert,
    String? notes,
    int? iconIndex,
    List<double>? availableSizes,
    String? sizeText,
    String? imageUrl,
    List<String>? images,
    double? weightGrams,
    String? catalogStatus,
  }) {
    return ProductItem(
      id: id ?? this.id,
      sku: sku ?? this.sku,
      stockQuantity: stockQuantity ?? this.stockQuantity,
      name: name ?? this.name,
      description: description ?? this.description,
      metal: metal ?? this.metal,
      salePrice: salePrice ?? this.salePrice,
      oldPrice: oldPrice ?? this.oldPrice,
      discountPercent: discountPercent ?? this.discountPercent,
      category: category ?? this.category,
      insert: insert ?? this.insert,
      notes: notes ?? this.notes,
      iconIndex: iconIndex ?? this.iconIndex,
      availableSizes: availableSizes ?? this.availableSizes,
      sizeText: sizeText ?? this.sizeText,
      imageUrl: imageUrl ?? this.imageUrl,
      images: images ?? this.images,
      weightGrams: weightGrams ?? this.weightGrams,
      catalogStatus: catalogStatus ?? this.catalogStatus,
    );
  }
}

/// Рассчитывает старую цену по скидке для админ-формы.
int calculateOldPriceFromDiscount(int salePrice, int discountPercent) {
  if (discountPercent <= 0 || discountPercent >= 100) return salePrice;
  return (salePrice / (1 - discountPercent / 100)).round();
}

/// Перечёркнутая «старая» цена для витрины (fallback ~30% маркетинг).
int displayOldPriceForProduct(ProductItem product) {
  final sale = product.salePrice;
  if (product.oldPrice == 0 || product.oldPrice == sale) {
    return (sale * 1.3).round();
  }
  return product.oldPrice;
}

/// Процент скидки для бейджа (из БД или из displayOld/sale).
int displayDiscountPercentForProduct(ProductItem product) {
  final sale = product.salePrice;
  if (product.discountPercent > 0 &&
      product.oldPrice != 0 &&
      product.oldPrice != sale) {
    return product.discountPercent;
  }
  final old = displayOldPriceForProduct(product);
  if (old <= sale) return 0;
  return (((old - sale) / old) * 100).round();
}

ProductItem _demoProduct({
  required String id,
  required String sku,
  required int stockQuantity,
  required String ruName,
  required String ruDescription,
  required String metal,
  required int salePrice,
  required int oldPrice,
  required int discountPercent,
  required String category,
  required String insert,
  int iconIndex = 0,
  List<double> availableSizes = const [],
}) {
  return ProductItem(
    id: id,
    sku: sku,
    stockQuantity: stockQuantity,
    name: demoLocalizedName(ruName),
    description: demoLocalizedDescription(ruDescription),
    metal: metal,
    salePrice: salePrice,
    oldPrice: oldPrice,
    discountPercent: discountPercent,
    category: category,
    insert: insert,
    iconIndex: iconIndex,
    availableSizes: availableSizes,
  );
}

/// Демонстрационный список товаров для главной и каталога.
final demoRecommendedProducts = <ProductItem>[
  _demoProduct(
    id: '1',
    sku: 'DJ-GOLD-001',
    stockQuantity: 4,
    ruName: 'Кольцо из белого золота с бриллиантом',
    ruDescription: 'Изысканное кольцо с бриллиантом огранки brilliant.',
    metal: 'Белое золото',
    salePrice: 890000,
    oldPrice: 2225000,
    discountPercent: 60,
    category: 'Кольца',
    insert: 'Бриллиант',
    availableSizes: [15, 15.5, 16, 16.5, 17],
  ),
  _demoProduct(
    id: '2',
    sku: 'DJ-EARR-002',
    stockQuantity: 7,
    ruName: 'Серьги с изумрудом',
    ruDescription: 'Элегантные серьги с натуральным изумрудом.',
    metal: 'Белое золото',
    salePrice: 1250000,
    oldPrice: 2841000,
    discountPercent: 56,
    iconIndex: 1,
    category: 'Серьги',
    insert: 'Изумруд',
  ),
  _demoProduct(
    id: '3',
    sku: 'DJ-PEND-003',
    stockQuantity: 12,
    ruName: 'Подвеска «Капля» с сапфиром',
    ruDescription: 'Подвеска каплевидной формы с сапфировой вставкой.',
    metal: 'Красное золото',
    salePrice: 450000,
    oldPrice: 938000,
    discountPercent: 52,
    iconIndex: 2,
    category: 'Подвеска',
    insert: 'Сапфир',
  ),
  _demoProduct(
    id: '4',
    sku: 'DJ-BRAC-004',
    stockQuantity: 15,
    ruName: 'Браслет с фианитами',
    ruDescription: 'Изящный браслет с фианитами по всему периметру.',
    metal: 'Серебро',
    salePrice: 125000,
    oldPrice: 250000,
    discountPercent: 50,
    iconIndex: 3,
    category: 'Браслеты',
    insert: 'Топаз',
  ),
  _demoProduct(
    id: '5',
    sku: 'DJ-HEART-005',
    stockQuantity: 9,
    ruName: 'Подвеска «Сердце»',
    ruDescription: 'Романтичная подвеска в форме сердца.',
    metal: 'Красное золото',
    salePrice: 320000,
    oldPrice: 744000,
    discountPercent: 57,
    iconIndex: 4,
    category: 'Подвеска',
    insert: 'Без вставок',
  ),
  _demoProduct(
    id: '6',
    sku: 'DJ-RING-006',
    stockQuantity: 3,
    ruName: 'Обручальное кольцо классическое',
    ruDescription: 'Классическое обручальное кольцо премиального качества.',
    metal: 'Платина',
    salePrice: 1500000,
    oldPrice: 3061000,
    discountPercent: 51,
    iconIndex: 5,
    category: 'Кольца',
    insert: 'Без вставок',
    availableSizes: [16, 16.5, 17, 17.5, 18],
  ),
  _demoProduct(
    id: '7',
    sku: 'DJ-WATCH-007',
    stockQuantity: 6,
    ruName: 'Часы «Dr. Jewelry Classic»',
    ruDescription: 'Премиальные часы коллекции Dr. Jewelry Classic.',
    metal: 'Белое золото',
    salePrice: 980000,
    oldPrice: 1885000,
    discountPercent: 48,
    iconIndex: 6,
    category: 'Часы',
    insert: 'Без вставок',
  ),
  _demoProduct(
    id: '8',
    sku: 'DJ-TOPAZ-008',
    stockQuantity: 11,
    ruName: 'Кольцо с топазом',
    ruDescription: 'Кольцо с яркой топазовой вставкой.',
    metal: 'Серебро',
    salePrice: 89000,
    oldPrice: 178000,
    discountPercent: 50,
    iconIndex: 0,
    category: 'Кольца',
    insert: 'Топаз',
    availableSizes: [15.5, 16, 16.5, 17],
  ),
];

/// Начальный ассортимент витрины (6 демо-товаров).
final initialCatalogProducts =
    List<ProductItem>.unmodifiable(demoRecommendedProducts.take(6));
