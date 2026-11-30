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

  /// Лицо: колонка названия/веса/цены/вставки (3.8 … 19.3 mm).
  static const double frontContentLeftMm = 3.8;
  static const double frontLeftColumnWidthMm = 9.2;
  static const double frontSizeColumnLeftMm = 13.4;
  static const double frontSizeColumnWidthMm = 5.6;

  static double mm(double value) => value * PdfPageFormat.mm;

  static PdfPageFormat get pageFormat => PdfPageFormat(
        mm(labelWidthMm),
        mm(labelHeightMm),
        marginAll: 0,
      );

  /// Левая половина: Y строк (mm от верха).
  static const double frontCategoryYMm = 0.45;
  static const double frontWeightYMm = 1.95;
  static const double frontPriceYMm = 4.15;
  static const double frontInsertYMm = 6.35;

  static const double frontSizeBlockTopYMm = 0.45;
  static const double frontSizeBlockHeightMm = 3.35;

  static const double fontCategoryPt = 5.0;
  static const double fontWeightPt = 5.6;
  static const double fontFrontSizePt = 7.0;
  static const double fontPricePt = 6.8;
  static const double fontInsertPt = 4.5;

  static const double textLineHeight = 1.0;
  static const double pdfLineSpacing = 0;

  /// Оборот: QR 8×8 @ 41.2×1.8 mm.
  static const double backQrLeftMm = 41.2;
  static const double backQrTopMm = 1.8;
  static const double backQrSizeMm = 8.0;

  /// Вертикальный размер вдоль правого края (центр поворота).
  static const double backRotatedSizeXMm = 57.4;
  static const double backRotatedSizeYMm = 6.0;
  static const double fontBackRotatedSizePt = 7.2;

  static const int frontInsertMaxChars = 18;

  static String clampFrontInserts(String raw) {
    final t = raw.trim();
    if (t.isEmpty) return '';
    if (t.length <= frontInsertMaxChars) return t;
    return '${t.substring(0, frontInsertMaxChars)}…';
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
  static int get frontSizeColumnXDots => mmToDots(frontSizeColumnLeftMm);
  static int get frontCategoryYDots => mmToDots(frontCategoryYMm);
  static int get frontWeightYDots => mmToDots(frontWeightYMm);
  static int get frontPriceYDots => mmToDots(frontPriceYMm);
  static int get frontInsertYDots => mmToDots(frontInsertYMm);
  static int get frontSizeYDots => mmToDots(frontSizeBlockTopYMm);

  static int get backQrLeftDots => mmToDots(backQrLeftMm);
  static int get backQrTopDots => mmToDots(backQrTopMm);
  static int get backQrCellDots => 3;

  static int get backRotatedSizeXDots => mmToDots(backRotatedSizeXMm);
  static int get backRotatedSizeYDots => mmToDots(backRotatedSizeYMm);
}

enum LabelPrinterProtocol {
  zpl,
  tspl,
}