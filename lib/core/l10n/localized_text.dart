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

    final fromDictionary = _attributeFromDictionary(trimmed, languageCode);
    if (fromDictionary != null) return fromDictionary;

    if (languageCode != AppLocaleCodes.ru) {
      final compound = _attributeCompoundFallback(trimmed, languageCode);
      if (compound != null) return compound;
      if (containsCyrillic(trimmed)) {
        final partial =
            localizeOrderHistoryProductName(trimmed, languageCode: languageCode);
        if (!containsCyrillic(partial)) return partial;
        if (trimmed.toLowerCase().contains('золото(585)')) {
          return _attributeFromDictionary('Золото(585)', languageCode) ?? partial;
        }
        if (trimmed.toLowerCase().contains('серебро(925)')) {
          return _attributeFromDictionary('Серебро(925)', languageCode) ?? partial;
        }
        return partial;
      }
    }

    return trimmed;
  }

  static String? _attributeFromDictionary(String trimmed, String languageCode) {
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
    return null;
  }

  static String? _attributeCompoundFallback(
    String trimmed,
    String languageCode,
  ) {
    var candidate = trimmed;
    final gluedPrefix = RegExp(r'^(Золото\(585\)|Серебро\(925\))(?=\S)');
    if (gluedPrefix.hasMatch(candidate)) {
      candidate = candidate.replaceFirstMapped(
        gluedPrefix,
        (match) => '${match.group(1)} ',
      );
    }

    final fromSpaced = _attributeFromDictionary(candidate, languageCode);
    if (fromSpaced != null) return fromSpaced;

    final goldMatch =
        RegExp(r'^Золото\s*\(\s*585\s*\)\s*(.+)$', caseSensitive: false)
            .firstMatch(candidate);
    if (goldMatch != null) {
      final tail = goldMatch.group(1)!.trim().toLowerCase();
      final synthetic = switch (tail) {
        'красное' || 'розовое' => 'Золото(585) красное',
        'жёлтое' || 'желтое' => 'Золото(585) жёлтое',
        'белое' => 'Золото(585) белое',
        _ => null,
      };
      if (synthetic != null) {
        return _attributeFromDictionary(synthetic, languageCode);
      }
    }

    final silverMatch =
        RegExp(r'^Серебро\s*\(\s*925\s*\)\s*(.+)$', caseSensitive: false)
            .firstMatch(candidate);
    if (silverMatch != null) {
      final tail = silverMatch.group(1)!.trim().toLowerCase();
      final synthetic = switch (tail) {
        'родированное' => '925 Родированное',
        'позолоченное' => '925 Позолоченное',
        'комбинированное' => '925 Комбинированное',
        _ => null,
      };
      if (synthetic != null) {
        return _attributeFromDictionary(synthetic, languageCode);
      }
    }

    if (RegExp(r'^925\s+', caseSensitive: false).hasMatch(candidate)) {
      final tail = candidate
          .replaceFirst(RegExp(r'^925\s+', caseSensitive: false), '')
          .trim()
          .toLowerCase();
      if (tail == 'комбинированное') {
        return _attributeFromDictionary('925 Комбинированное', languageCode);
      }
      if (tail == 'родированное') {
        return _attributeFromDictionary('925 Родированное', languageCode);
      }
      if (tail == 'позолоченное') {
        return _attributeFromDictionary('925 Позолоченное', languageCode);
      }
    }

    return null;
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