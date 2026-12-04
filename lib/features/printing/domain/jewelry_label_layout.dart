import 'package:pdf/pdf.dart';

/// Горизонтальная гантелька 60 × 12 mm (лицо · перемычка · оборот по оси X).
abstract final class JewelryLabelLayout {
  static const double labelWidthMm = 60.0;
  static const double labelHeightMm = 12.0;

  static const double earInsetMm = 0.8;

  /// Линии отреза (вертикальные, между ушками и перемычкой).
  static const double leftCutLineMm = 20.0;
  static const double rightCutLineMm = 40.0;

  static const double frontEarLeftMm = 1.0;
  static const double frontEarRightMm = 20.0;
  static const double bridgeLeftMm = 20.0;
  static const double bridgeRightMm = 40.0;
  static const double backEarLeftMm = 40.0;
  static const double backEarRightMm = 59.0;

  /// Лицо: рабочая полоса X = 3.8 … 19.3 mm (зазор 0.7 mm до перемычки 20.0).
  static const double frontContentLeftMm = 3.8;
  static const double frontContentRightMm = 19.3;
  static const double frontLeftColumnWidthMm = 6.5;
  static const double frontSizeColumnLeftMm = 10.5;
  static const double frontSizeColumnWidthMm = 8.8;

  static double get frontFullContentWidthMm =>
      frontContentRightMm - frontContentLeftMm;

  static double mm(double value) => value * PdfPageFormat.mm;

  static PdfPageFormat get pageFormat => PdfPageFormat(
        mm(labelWidthMm),
        mm(labelHeightMm),
        marginAll: 0,
      );

  /// Лицо: 4 уровня сверху вниз (mm), с зазором между полосами.
  static const double frontRowGapMm = 0.12;

  static const double frontRow1YMm = 0.28;
  static const double frontRow1BandHeightMm = 1.82;

  static const double frontRow2SizeYMm =
      frontRow1YMm + frontRow1BandHeightMm + frontRowGapMm;
  static const double frontRow2BandHeightMm = 2.28;

  static const double frontRow3PriceYMm =
      frontRow2SizeYMm + frontRow2BandHeightMm + frontRowGapMm;
  static const double frontRow3BandHeightMm = 2.92;

  static const double frontRow4InsertYMm =
      frontRow3PriceYMm + frontRow3BandHeightMm + frontRowGapMm;
  static const double frontRow4BandHeightMm = 1.72;

  static const double frontInsertLine2OffsetMm = frontRow4BandHeightMm;

  static const double frontCategoryYMm = frontRow1YMm;
  static const double frontSizeLineYMm = frontRow2SizeYMm;
  static const double frontPriceYMm = frontRow3PriceYMm;
  static const double frontInsertYMm = frontRow4InsertYMm;

  /// Строка 1: только название изделия на всю ширину левого ушка.
  static double get frontRow1ContentWidthMm => frontFullContentWidthMm;

  /// Строка 2: объединённая линия (описание • размер • вес) на всю ширину ушка.
  static double get frontRow2CombinedWidthMm => frontFullContentWidthMm;

  @Deprecated('Строка 2 — единая row2CombinedLine')
  static const double frontRow2SizeWidthMm = 9.2;
  @Deprecated('Строка 2 — единая row2CombinedLine')
  static const double frontRow2WeightWidthMm = 5.6;
  @Deprecated('Строка 2 — единая row2CombinedLine')
  static const double frontRow2WeightLeftMm =
      frontContentRightMm - frontRow2WeightWidthMm;

  @Deprecated('Используйте frontRow1ContentWidthMm')
  static const double frontRow1NameWidthMm = 10.2;
  @Deprecated('Вес на строке 2 справа')
  static const double frontRow1WeightWidthMm = 5.3;
  @Deprecated('Вес на строке 2 справа')
  static double get frontRow1WeightLeftMm => frontRow2WeightLeftMm;

  /// Строка 3: только цена на всю ширину левого ушка (3.8 … 19.3 mm).
  static double get frontRow3PriceWidthMm => frontFullContentWidthMm;

  @Deprecated('Описание перенесено на строку 2')
  static const double frontRow3PriceRightMm = 11.1;
  @Deprecated('Описание перенесено на строку 2')
  static const double frontDescriptionLeftMm = 11.5;
  @Deprecated('Описание перенесено на строку 2')
  static const double frontDescriptionWidthMm =
      frontContentRightMm - frontDescriptionLeftMm;

  /// Кегли для термопечати TSC TE310 (все поля — Bold).
  static const double fontCategoryPt = 6.2;
  static const double fontFrontSizeLinePt = 6.6;
  static const double fontFrontWeightPt = 7.2;
  static const double fontRow2CombinedPt = 5.8;
  static const double fontPricePt = 7.9;
  static const double fontInsertPt = 5.4;
  @Deprecated('Используйте fontRow2CombinedPt')
  static const double fontDescriptionPt = fontRow2CombinedPt;
  static const int fontRow2CombinedZplHeight = 18;
  @Deprecated('Используйте fontRow2CombinedZplHeight')
  static const int fontDescriptionZplHeight = fontRow2CombinedZplHeight;

  static const double textLineHeight = 1.0;
  static const double frontInsertLineHeight = 1.05;
  static const double pdfLineSpacing = 0;

  /// Оборот: QR + вертикальный размер (сдвиг ~2.3 mm вправо от прежних 41.2 / 49.8).
  static const double backQrLeftMm = 43.5;
  static const double backQrTopMm = 1.8;
  static const double backQrSizeMm = 8.0;
  static const double backQrToTextGapMm = 1.0;

  static const double backTextLeftMm = backQrLeftMm + backQrSizeMm + backQrToTextGapMm;
  static const double backTextRightMm = 58.7;
  static const double backTextWidthMm = backTextRightMm - backTextLeftMm;

  static const double backRotatedSizeTopYMm = 1.2;
  static const double backRotatedSizeBottomYMm = 10.8;
  static const double backRotatedSizeZoneHeightMm =
      backRotatedSizeBottomYMm - backRotatedSizeTopYMm;

  static const double backRotatedSizeXMm =
      backTextLeftMm + backTextWidthMm / 2;
  static const double backRotatedSizeYMm = 6.0;
  static const double fontBackRotatedSizePt = 7.8;

  static const int frontDescriptionMaxChars = 12;

  static String clampFrontDescription(String raw) {
    final t = raw.trim();
    if (t.isEmpty) return '';
    if (t.length <= frontDescriptionMaxChars) return t;
    return t.substring(0, frontDescriptionMaxChars);
  }

  static const int frontInsertMaxChars = 44;

  static String clampFrontInserts(String raw) {
    final t = raw.trim();
    if (t.isEmpty) return '';
    if (t.length <= frontInsertMaxChars) return t;
    return '${t.substring(0, frontInsertMaxChars)}…';
  }

  /// До 2 строк вставки без обрезки середины слова, если возможно.
  static List<String> frontInsertLines(String raw) {
    final t = clampFrontInserts(raw).trim();
    if (t.isEmpty) return const [];
    const maxPerLine = 22;
    if (t.length <= maxPerLine) return [t];
    final breakAt = t.lastIndexOf(' ', maxPerLine);
    if (breakAt >= 10) {
      final a = t.substring(0, breakAt).trim();
      final b = t.substring(breakAt).trim();
      if (b.isNotEmpty) return [a, b];
      return [a];
    }
    final hard = t.substring(0, maxPerLine).trim();
  final rest = t.substring(maxPerLine).trim();
    if (rest.isEmpty) return [hard];
    return [hard, rest];
  }

  // Legacy 300 DPI термопринтер (SIZE берёт [labelWidthMm] × [labelHeightMm]).
  static const int dpi = 300;
  static const double dotsPerMm = dpi / 25.4;
  static const int labelWidthDots = 709;
  static const int labelHeightDots = 142;

  static int mmToDots(double mm) => (mm * dotsPerMm).round();

  /// TSPL: ROTATE 0|90|180|270 → код 0–3.
  static const int tsplRotateNone = 0;
  static const int tsplRotate90 = 1;
  static const int tsplRotate180 = 2;
  static const int tsplRotate270 = 3;

  /// Печатные границы лицевого ушка в dots (для TSPL/ZPL).
  static int get textOriginXDots => mmToDots(frontContentLeftMm);
  static int get frontRow2WeightXDots => mmToDots(frontRow2WeightLeftMm);

  @Deprecated('Используйте frontRow2WeightXDots')
  static int get frontRow1WeightXDots => frontRow2WeightXDots;
  static int get frontDescriptionXDots => mmToDots(frontDescriptionLeftMm);
  static int get frontSizeColumnXDots => mmToDots(frontSizeColumnLeftMm);
  static int get frontCategoryYDots => mmToDots(frontCategoryYMm);
  static int get frontSizeLineYDots => mmToDots(frontSizeLineYMm);
  static int get frontPriceYDots => mmToDots(frontPriceYMm);
  static int get frontInsertYDots => mmToDots(frontInsertYMm);
  static int get frontInsertLine2YDots =>
      mmToDots(frontInsertYMm + frontInsertLine2OffsetMm);
  static int get backQrLeftDots => mmToDots(backQrLeftMm);
  static int get backQrTopDots => mmToDots(backQrTopMm);
  static int get backQrCellDots => 3;

  static int get backRotatedSizeXDots => mmToDots(backRotatedSizeXMm);
  static int get backRotatedSizeYDots => mmToDots(backRotatedSizeYMm);
  static int get backTextLeftDots => mmToDots(backTextLeftMm);
}

enum LabelPrinterProtocol {
  zpl,
  tspl,
}