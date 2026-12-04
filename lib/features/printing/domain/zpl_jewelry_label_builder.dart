import 'jewelry_label_data.dart';
import 'jewelry_label_layout.dart';

/// ZPL для гантельки 60×12 mm (лицо + QR + вертикальный размер, UTF-8 ^CI28).
abstract final class ZplJewelryLabelBuilder {
  static String build(JewelryLabelData data) {
    final buffer = StringBuffer()
      ..writeln('^XA')
      ..writeln('^CI28')
      ..writeln('^PW${JewelryLabelLayout.labelWidthDots}')
      ..writeln('^LL${JewelryLabelLayout.labelHeightDots}')
      ..writeln('^LH0,0');

    _lineEmphasis(
      buffer,
      JewelryLabelLayout.textOriginXDots,
      JewelryLabelLayout.frontCategoryYDots,
      data.category,
      17,
    );

    if (data.hasBackSize) {
      _lineEmphasis(
        buffer,
        JewelryLabelLayout.textOriginXDots,
        JewelryLabelLayout.frontSizeLineYDots,
        data.frontSizeLine,
        20,
      );
    }

    if (data.hasWeight) {
      _lineEmphasis(
        buffer,
        JewelryLabelLayout.frontRow2WeightXDots,
        JewelryLabelLayout.frontSizeLineYDots,
        data.weightLine,
        22,
      );
    }

    _lineEmphasis(
      buffer,
      JewelryLabelLayout.textOriginXDots,
      JewelryLabelLayout.frontPriceYDots,
      data.showroomPriceLine,
      26,
    );

    if (data.hasDescription) {
      _lineEmphasis(
        buffer,
        JewelryLabelLayout.frontDescriptionXDots,
        JewelryLabelLayout.frontPriceYDots,
        data.frontDescriptionWithBullet,
        JewelryLabelLayout.fontDescriptionZplHeight,
      );
    }

    final insertLines = data.frontInsertLines;
    for (var i = 0; i < insertLines.length; i++) {
      _lineEmphasis(
        buffer,
        JewelryLabelLayout.textOriginXDots,
        i == 0
            ? JewelryLabelLayout.frontInsertYDots
            : JewelryLabelLayout.frontInsertLine2YDots,
        insertLines[i],
        15,
      );
    }

    final qr = _escapeZpl(data.qrPayload);
    buffer.writeln(
      '^FO${JewelryLabelLayout.backQrLeftDots},'
      '${JewelryLabelLayout.backQrTopDots}'
      '^BQN,2,${JewelryLabelLayout.backQrCellDots}'
      '^FDQA,$qr^FS',
    );

    if (data.hasBackSize) {
      buffer.writeln(
        '^FO${JewelryLabelLayout.backTextLeftDots},'
        '${JewelryLabelLayout.mmToDots(JewelryLabelLayout.backRotatedSizeTopYMm)}'
        '^A0R,26,24'
        '^FD${_escapeZpl(data.backRotatedSizeLine)}^FS',
      );
    }

    buffer.writeln('^XZ');
    return buffer.toString();
  }

  static void _line(
    StringBuffer buffer,
    int x,
    int y,
    String text,
    int height,
  ) {
    if (text.trim().isEmpty) return;
    buffer.writeln(
      '^FO$x,$y'
      '^A0N,$height,$height'
      '^FD${_escapeZpl(text)}^FS',
    );
  }

  static void _lineEmphasis(StringBuffer buffer, int x, int y, String text, int h) {
    if (text.trim().isEmpty) return;
    _line(buffer, x, y, text, h);
    _line(buffer, x + 1, y, text, h);
  }

  static String _escapeZpl(String raw) {
    return raw
        .replaceAll('^', ' ')
        .replaceAll('~', ' ')
        .replaceAll('\n', ' ')
        .trim();
  }
}