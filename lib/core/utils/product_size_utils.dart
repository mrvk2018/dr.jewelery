import 'dart:convert';

/// Парсит положительное число размера (скаляр или строка).
double? parsePositiveProductSize(Object? raw) {
  if (raw == null) return null;
  if (raw is num) {
    final value = raw.toDouble();
    return value > 0 ? value : null;
  }
  final text = raw.toString().trim().replaceAll(',', '.');
  if (text.isEmpty) return null;
  final value = double.tryParse(text);
  if (value == null || value <= 0) return null;
  return value;
}

/// Сырой jsonb/list `available_sizes` → список элементов.
List<Object?> parseAvailableSizesFieldElements(Object? raw) {
  if (raw == null) return const [];
  if (raw is List) return raw;
  if (raw is String) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return const [];
    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is List) return decoded;
    } catch (_) {
      return const [];
    }
  }
  return const [];
}

/// Первое положительное число в `available_sizes`.
double? firstPositiveSizeFromAvailableSizes(Object? raw) {
  for (final elem in parseAvailableSizesFieldElements(raw)) {
    final value = parsePositiveProductSize(elem);
    if (value != null) return value;
  }
  return null;
}

/// Размер для UI админки: `size_value`, иначе первый элемент `available_sizes`.
double productDisplaySizeFromRow(Map<String, dynamic> row) {
  final fromScalar = parsePositiveProductSize(row['size_value']);
  if (fromScalar != null) return fromScalar;
  return firstPositiveSizeFromAvailableSizes(row['available_sizes']) ?? 0.0;
}

String _formatSizeNumber(double value) {
  if (value == value.roundToDouble()) {
    return value.toInt().toString();
  }
  final text = value.toStringAsFixed(2);
  return text.replaceAll(RegExp(r'\.?0+$'), '');
}

/// Подпись размера для таблиц / карточек / бирки.
String productSizeLabelFromRow(Map<String, dynamic> row) {
  final text = row['size_text']?.toString().trim();
  if (text != null && text.isNotEmpty) return text;
  final value = productDisplaySizeFromRow(row);
  if (value <= 0) return '—';
  return _formatSizeNumber(value);
}

/// Текст для поля «Размер» при открытии формы редактирования.
String productSizeEditInitialText(Map<String, dynamic> row) {
  final text = row['size_text']?.toString().trim();
  if (text != null && text.isNotEmpty) return text;
  final value = productDisplaySizeFromRow(row);
  if (value <= 0) return '';
  return _formatSizeNumber(value);
}

class ParsedProductSizeInput {
  const ParsedProductSizeInput({
    required this.sizeValue,
    required this.availableSizes,
    required this.sizeText,
  });

  final double? sizeValue;
  final List<double> availableSizes;
  final String? sizeText;
}

final RegExp _sizeRangePattern = RegExp(
  r'^(\d+(?:[.,]\d+)?)\s*([-/\\])\s*(\d+(?:[.,]\d+)?)$',
);

double? _parseSizeNumberToken(String raw) {
  final text = raw.trim().replaceAll(',', '.');
  if (text.isEmpty) return null;
  final value = double.tryParse(text);
  if (value == null || value <= 0) return null;
  return value;
}

/// Разбирает ввод админки: одно число или диапазон `18-20`, `18/20`, `18\20`.
ParsedProductSizeInput parseProductSizeInput(String raw) {
  var trimmed = raw.trim();
  if (trimmed.isEmpty) {
    return const ParsedProductSizeInput(
      sizeValue: null,
      availableSizes: [],
      sizeText: null,
    );
  }

  trimmed = trimmed.replaceAll('\\', '/');

  final range = _sizeRangePattern.firstMatch(trimmed);
  if (range != null) {
    final a = _parseSizeNumberToken(range.group(1)!);
    final sep = range.group(2)!;
    final b = _parseSizeNumberToken(range.group(3)!);
    if (a != null && b != null) {
      final lo = a <= b ? a : b;
      final hi = a <= b ? b : a;
      final labelSep = sep == '/' ? '/' : '-';
      final sizeText = '${_formatSizeNumber(lo)}$labelSep${_formatSizeNumber(hi)}';
      return ParsedProductSizeInput(
        sizeValue: lo,
        availableSizes: [lo, hi],
        sizeText: sizeText,
      );
    }
  }

  final single = _parseSizeNumberToken(trimmed.replaceAll(',', '.'));
  if (single != null) {
    return ParsedProductSizeInput(
      sizeValue: single,
      availableSizes: [single],
      sizeText: null,
    );
  }

  return const ParsedProductSizeInput(
    sizeValue: null,
    availableSizes: [],
    sizeText: null,
  );
}

/// Payload для Supabase: `size_value`, `available_sizes`, `size_text`.
Map<String, dynamic> productSizeDbFieldsFromInput(String rawInput) {
  final parsed = parseProductSizeInput(rawInput);
  if (parsed.sizeValue != null && parsed.availableSizes.isNotEmpty) {
    return {
      'size_value': parsed.sizeValue,
      'available_sizes': parsed.availableSizes,
      'size_text': parsed.sizeText,
    };
  }
  return {
    'size_value': null,
    'available_sizes': const <double>[],
    'size_text': null,
  };
}

/// Подпись размера в клиентской модели [ProductItem].
String productSizeDisplayLabel({
  String? sizeText,
  List<double> availableSizes = const [],
}) {
  final text = sizeText?.trim();
  if (text != null && text.isNotEmpty) return text;
  if (availableSizes.isNotEmpty) {
    return _formatSizeNumber(availableSizes.first);
  }
  return '';
}