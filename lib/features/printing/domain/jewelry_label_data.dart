import '../../../core/constants/jewelry_category_subtypes.dart';
import '../../../core/utils/product_size_utils.dart';
import '../../../core/utils/showroom_price_utils.dart';
import '../../../core/utils/won_format.dart';
import 'jewelry_label_layout.dart';

/// DTO гантельки 60×12 mm: лицо / оборот / QR.
class JewelryLabelData {
  const JewelryLabelData({
    required this.category,
    this.subtype = '',
    required this.weightLine,
    this.sizeLine = '',
    required this.showroomPriceKrw,
    required this.insertsLine,
    required this.descriptionLine,
    required this.qrPayload,
    required this.sku,
    this.productName = '',
    this.probeSizeWeightLine = '',
  });

  final String category;
  final String subtype;
  final String weightLine;
  final String sizeLine;
  final int showroomPriceKrw;
  final String insertsLine;
  final String descriptionLine;
  final String qrPayload;
  final String sku;

  /// Legacy / TSPL fallback.
  final String productName;
  final String probeSizeWeightLine;

  String get showroomPriceLine =>
      formatShowroomWonForJewelryLabel(showroomPriceKrw);

  String get priceLine => 'Цена: ${formatWonForLabel(showroomPriceKrw)}';

  bool get hasBackSize {
    final t = sizeLine.trim();
    return t.isNotEmpty && t != '—' && t != '-';
  }

  String get frontSizeLine =>
      hasBackSize ? 'р. ${sizeLine.trim()}' : '';

  String get backRotatedSizeLine =>
      hasBackSize ? sizeLine.trim() : '';

  bool get hasFrontInsert {
    final t = insertsLine.trim();
    return t.isNotEmpty && t != '—' && t != '-' && t != 'Без камней';
  }

  String get frontInsertsLine => hasFrontInsert
      ? JewelryLabelLayout.clampFrontInserts(insertsLine)
      : '';

  List<String> get frontInsertLines => hasFrontInsert
      ? JewelryLabelLayout.frontInsertLines(insertsLine)
      : const [];

  bool get hasDescription {
    final t = descriptionLine.trim();
    return t.isNotEmpty && t != '—' && t != '-';
  }

  String get frontDescriptionLine => hasDescription
      ? _normalizeDescriptionCaratUnits(descriptionLine.trim())
      : '';

  bool get hasWeight {
    final t = weightLine.trim();
    return t.isNotEmpty && t != '—' && t != '-';
  }

  /// Строка 2 слева: notes и/или размер (без веса).
  String get row2LeftLine {
    final parts = <String>[
      if (hasDescription) frontDescriptionLine,
      if (hasBackSize) frontSizeLine,
    ];
    return parts.join(' • ');
  }

  /// Строка 2 справа: вес.
  String get row2RightLine => hasWeight ? weightLine.trim() : '';

  bool get hasRow2Left => row2LeftLine.isNotEmpty;
  bool get hasRow2Right => row2RightLine.isNotEmpty;
  bool get hasRow2Both => hasRow2Left && hasRow2Right;
  bool get hasRow2Combined => hasRow2Left || hasRow2Right;

  /// TSPL/ZPL: одна строка без разнесения по краям.
  String get row2CombinedLine {
    if (hasRow2Both) return '$row2LeftLine • $row2RightLine';
    if (hasRow2Left) return row2LeftLine;
    return row2RightLine;
  }

  factory JewelryLabelData.fromProductMap(Map<String, dynamic> map) {
    final nameText = _resolveProductName(map);
    final parsed = parseJewelryProductCategoryFromRow(
      nameText: nameText,
      categoryColumn: map['category']?.toString(),
    );

    final category = _resolveLabelCategory(
      map: map,
      parsed: parsed,
      nameText: nameText,
    );

    final subtype = parsed.catalogSubtype ??
        parsed.customSubtype ??
        _subtypeFromName(nameText, category);

    final weightRaw = map['weight_grams'];
    final weightLine = _formatWeightLine(weightRaw);

    final sizeNum = productDisplaySizeFromRow(map);
    final sizeLine = sizeNum > 0 ? _formatNum(sizeNum) : '';

    final showroomPrice = productShowroomListPriceKrw(map);

    final inserts = _resolveInserts(map);
    final description = _normalizeDescriptionCaratUnits(_resolveDescription(map));

    final sku = (map['sku'] ?? '').toString().trim();
    final productId = map['id']?.toString().trim() ?? '';
    final qr = productId.isNotEmpty
        ? productId
        : (map['qr_code_payload'] ?? sku).toString().trim();

    final probe = _probeFromMap(map);
    final legacyProbeLine = [
      probe,
      sizeLine,
      weightRaw != null ? _formatNum(weightRaw) : '',
    ].where((p) => p.isNotEmpty).join(' / ');

    return JewelryLabelData(
      category: category.isEmpty ? '—' : category,
      subtype: subtype,
      weightLine: weightLine.isEmpty ? '—' : weightLine,
      sizeLine: sizeLine,
      showroomPriceKrw: showroomPrice.clamp(0, 999999999),
      insertsLine: inserts,
      descriptionLine: description,
      qrPayload: qr,
      sku: sku.isEmpty ? '—' : sku,
      productName: nameText,
      probeSizeWeightLine:
          legacyProbeLine.isEmpty ? '—' : legacyProbeLine,
    );
  }

  /// Верхняя строка бирки: только «Категория изделия», без SKU/веса/вставок.
  static String _resolveLabelCategory({
    required Map<String, dynamic> map,
    required ParsedJewelryProductCategory parsed,
    required String nameText,
  }) {
    final categoryCol = map['category']?.toString().trim() ?? '';

    if (categoryCol.isNotEmpty) {
      if (isKnownJewelryMainCategory(categoryCol)) {
        return canonicalJewelryMainCategory(categoryCol);
      }
      if (!_isCompositeProductTitle(categoryCol)) {
        return categoryCol;
      }
    }

    if (!parsed.isOther &&
        parsed.mainCategory != kJewelryCategoryOther) {
      return parsed.mainCategory;
    }

    final fromName = _extractCategoryFromLegacyTitle(nameText);
    if (fromName.isNotEmpty) return fromName;

    return '';
  }

  static bool _isCompositeProductTitle(String text) {
    final t = text.trim();
    if (t.isEmpty) return false;
    if (t.contains(kJewelryCategorySubtypeSeparator)) return false;
    final words = t.split(RegExp(r'\s+'));
    if (words.length < 2) return false;
    return RegExp(r'\d').hasMatch(t);
  }

  static String _extractCategoryFromLegacyTitle(String nameText) {
    final name = nameText.trim();
    if (name.isEmpty) return '';

    if (name.contains(kJewelryCategorySubtypeSeparator)) {
      final first = name.split(kJewelryCategorySubtypeSeparator).first.trim();
      if (first.isNotEmpty) {
        return isKnownJewelryMainCategory(first)
            ? canonicalJewelryMainCategory(first)
            : first;
      }
    }

    final firstToken = name.split(RegExp(r'\s+')).first.trim();
    if (firstToken.isEmpty) return '';

    if (isKnownJewelryMainCategory(firstToken)) {
      return canonicalJewelryMainCategory(firstToken);
    }
    return firstToken;
  }

  static String _subtypeFromName(String name, String category) {
    if (!name.contains(kJewelryCategorySubtypeSeparator)) return '';
    final parts = name.split(kJewelryCategorySubtypeSeparator);
    if (parts.length < 2) return '';
    if (parts.first.trim().toLowerCase() != category.toLowerCase()) {
      return '';
    }
    return parts.sublist(1).join(kJewelryCategorySubtypeSeparator).trim();
  }

  static String _formatWeightLine(Object? value) {
    if (value == null) return '';
    final text = _formatNum(value);
    if (text.isEmpty) return '';
    return '$text г';
  }

  static String _probeFromMap(Map<String, dynamic> map) {
    final metal = map['metal_type']?.toString().trim() ?? '';
    if (metal.isNotEmpty) return metal;
    return map['metal']?.toString().trim() ?? '';
  }

  static String _resolveInserts(Map<String, dynamic> map) {
    final gems = map['gem_inserts']?.toString().trim() ?? '';
    if (gems.isNotEmpty && gems != '—' && gems != '-') return gems;
    final insert = map['insert']?.toString().trim() ?? '';
    if (insert.isNotEmpty && insert != '—' && insert != '-') {
      return insert;
    }
    return '';
  }

  /// Краткое описание справа от цены — только поле `notes` (без description/name).
  static String _resolveDescription(Map<String, dynamic> map) {
    return map['notes']?.toString().trim() ?? '';
  }

  static final RegExp _caratAfterDigit =
      RegExp(r'(\d)\s*ct\b', caseSensitive: false);
  static final RegExp _standaloneCarat = RegExp(r'\bct\b', caseSensitive: false);

  /// Караты в notes: `0.016ct` → `0.016CT`, отдельное `ct` → `CT`.
  static String _normalizeDescriptionCaratUnits(String raw) {
    if (raw.isEmpty) return raw;
    var s = raw.replaceAllMapped(_caratAfterDigit, (m) => '${m[1]}CT');
    s = s.replaceAllMapped(_standaloneCarat, (_) => 'CT');
    return s;
  }

  static String _formatNum(Object? value) {
    if (value == null) return '';
    if (value is num) {
      final d = value.toDouble();
      if (d == d.roundToDouble()) return '${d.toInt()}';
      return d.toStringAsFixed(2);
    }
    return value.toString().trim();
  }

  static String _resolveProductName(Map<String, dynamic> map) {
    final rawName = map['name'];
    if (rawName is Map) {
      for (final key in ['ru', 'ko', 'en', 'kk', 'uz']) {
        final localized = rawName[key]?.toString().trim();
        if (localized != null && localized.isNotEmpty) return localized;
      }
    }
    return _firstNonEmpty([
      map['product_name']?.toString(),
      rawName?.toString(),
      map['notes']?.toString(),
      map['sku']?.toString(),
    ]);
  }

  static String _firstNonEmpty(List<String?> candidates) {
    for (final c in candidates) {
      final t = c?.trim();
      if (t != null && t.isNotEmpty) return t;
    }
    return 'Изделие';
  }
}