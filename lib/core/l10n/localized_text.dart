import 'app_locale_codes.dart';
import 'catalog_copy.dart';
import 'l10n_format.dart';

export 'catalog_copy.dart';

/// Утилиты для работы с Map локализованных текстов.
abstract final class LocalizedText {
  static final RegExp _cyrillic = RegExp(r'[\u0400-\u04FF]');

  static bool containsCyrillic(String text) => _cyrillic.hasMatch(text);

  static String resolve(
    Map<String, String> values, {
    required String languageCode,
    String fallback = AppLocaleCodes.ru,
    String category = '',
    String metal = '',
    String sku = '',
  }) {
    if (values.isEmpty) {
      return _maybeComposeTitle(
        languageCode: languageCode,
        category: category,
        metal: metal,
        sku: sku,
      );
    }

    if (languageCode != AppLocaleCodes.ru) {
      final localeValue = values[languageCode]?.trim() ?? '';
      if (localeValue.isEmpty || containsCyrillic(localeValue)) {
        final composed = _maybeComposeTitle(
          languageCode: languageCode,
          category: category,
          metal: metal,
          sku: sku,
        );
        if (composed.isNotEmpty) return composed;
      } else {
        return localeValue;
      }
    }

    return values[languageCode] ??
        values[fallback] ??
        values.values.firstWhere((value) => value.isNotEmpty, orElse: () => '');
  }

  static String resolveProductName({
    required Map<String, String> values,
    required String languageCode,
    required String category,
    required String metal,
    required String sku,
  }) {
    return resolve(
      values,
      languageCode: languageCode,
      category: category,
      metal: metal,
      sku: sku,
    );
  }

  static String _maybeComposeTitle({
    required String languageCode,
    required String category,
    required String metal,
    required String sku,
  }) {
    final skuPart = sku.trim();
    if (category.trim().isEmpty && metal.trim().isEmpty && skuPart.isEmpty) {
      return '';
    }
    final metalPart = attribute(metal, languageCode: languageCode);
    final categoryPart = attribute(category, languageCode: languageCode);
    final template = productDetail('composedTitle', languageCode: languageCode);
    return formatL10n(template, {
      'metal': metalPart,
      'category': categoryPart,
      'sku': skuPart,
    }).replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static Map<String, String> single(String languageCode, String text) {
    return {languageCode: text};
  }

  static Map<String, String> fromRussianBase({
    required String ruName,
    required String ruDescription,
    Map<String, String>? nameOverrides,
    Map<String, String>? descriptionOverrides,
  }) {
    final names = Map<String, String>.from(demoLocalizedName(ruName));
    final descriptions =
        Map<String, String>.from(demoLocalizedDescription(ruDescription));
    if (nameOverrides != null) names.addAll(nameOverrides);
    if (descriptionOverrides != null) descriptions.addAll(descriptionOverrides);
    return names;
  }

  /// Целая строка атрибута каталога (металл, категория, вставка).
  static String attribute(String value, {required String languageCode}) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return trimmed;

    final direct = catalogAttributeTranslations[trimmed];
    if (direct != null) {
      return resolve(direct, languageCode: languageCode);
    }

    final normalized = trimmed.toLowerCase();
    for (final entry in catalogAttributeTranslations.entries) {
      if (entry.key.trim().toLowerCase() == normalized) {
        return resolve(entry.value, languageCode: languageCode);
      }
    }

    return trimmed;
  }

  static String productDetail(String key, {required String languageCode}) {
    final map = productDetailCopy[key];
    if (map == null) return key;
    return resolve(map, languageCode: languageCode);
  }

  static String productDetailFormat(
    String key, {
    required String languageCode,
    required Map<String, Object?> params,
  }) {
    return formatL10n(
      productDetail(key, languageCode: languageCode),
      params,
    );
  }

  static final RegExp cyrillicText = RegExp(r'[А-Яа-яЁё]');

  /// Фильтр-чипы: один визуальный label — один чип.
  static List<String> dedupeCatalogChipOptions(
    List<String> options, {
    required String languageCode,
  }) {
    final seenLabels = <String>{};
    final deduped = <String>[];
    for (final option in options) {
      final label = attribute(option, languageCode: languageCode);
      if (seenLabels.add(label)) {
        deduped.add(option);
      }
    }
    return deduped;
  }

  /// История заказов: подмена кириллических фрагментов на локаль каталога.
  static String localizeOrderHistoryProductName(
    String productName, {
    required String languageCode,
  }) {
    if (languageCode == AppLocaleCodes.ru ||
        !cyrillicText.hasMatch(productName)) {
      return productName;
    }
    final keys = catalogAttributeTranslations.keys.toList()
      ..sort((a, b) => b.length.compareTo(a.length));
    var result = productName;
    for (final key in keys) {
      if (result.contains(key)) {
        final translated = attribute(key, languageCode: languageCode);
        result = result.replaceAll(key, translated);
      }
    }
    return result;
  }

  static bool containsQuery(Map<String, String> values, String query) {
    final normalized = query.trim().toLowerCase();
    if (normalized.isEmpty) return true;
    return values.values.any((value) => value.toLowerCase().contains(normalized));
  }
}

/// Полные фразы каталога на 5 языках. Без пословного replace.
Map<String, String> demoLocalizedName(String ru) {
  final full = catalogNameTranslations[ru];
  if (full != null) return Map<String, String>.from(full);
  return {for (final code in AppLocaleCodes.all) code: ru};
}

Map<String, String> demoLocalizedDescription(String ru) {
  final full = catalogDescriptionTranslations[ru];
  if (full != null) return Map<String, String>.from(full);
  return {for (final code in AppLocaleCodes.all) code: ru};
}