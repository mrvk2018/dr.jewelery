import 'jewelry_label_data.dart';
import 'jewelry_label_layout.dart';

/// TSPL для гантельки 60×12 mm (лицо + QR + вертикальный размер).
abstract final class TsplJewelryLabelBuilder {
  static String build(JewelryLabelData data) {
    final buffer = StringBuffer()
      ..writeln(
        'SIZE ${JewelryLabelLayout.labelWidthMm} mm, '
        '${JewelryLabelLayout.labelHeightMm} mm',
      )
      ..writeln('GAP 2 mm, 0 mm')
      ..writeln('DIRECTION 1')
      ..writeln('CODEPAGE UTF-8')
      ..writeln('CLS');

    _textEmphasis(
      buffer,
      JewelryLabelLayout.textOriginXDots,
      JewelryLabelLayout.frontCategoryYDots,
      data.category,
      font: '2',
    );

    if (data.hasBackSize) {
      _textEmphasis(
        buffer,
        JewelryLabelLayout.textOriginXDots,
        JewelryLabelLayout.frontSizeLineYDots,
        data.frontSizeLine,
        font: '3',
      );
    }

    if (data.hasWeight) {
      _textEmphasis(
        buffer,
        JewelryLabelLayout.frontRow2WeightXDots,
        JewelryLabelLayout.frontSizeLineYDots,
        data.weightLine,
        font: '3',
      );
    }

    _textEmphasis(
      buffer,
      JewelryLabelLayout.textOriginXDots,
      JewelryLabelLayout.frontPriceYDots,
      data.showroomPriceLine,
      font: '5',
    );

    if (data.hasDescription) {
      _textEmphasis(
        buffer,
        JewelryLabelLayout.frontDescriptionXDots,
        JewelryLabelLayout.frontPriceYDots,
        data.frontDescriptionWithBullet,
        font: '2',
      );
    }

    final insertLines = data.frontInsertLines;
    for (var i = 0; i < insertLines.length; i++) {
      _textEmphasis(
        buffer,
        JewelryLabelLayout.textOriginXDots,
        i == 0
            ? JewelryLabelLayout.frontInsertYDots
            : JewelryLabelLayout.frontInsertLine2YDots,
        insertLines[i],
        font: '2',
      );
    }

    final qrEscaped = _escapeTspl(data.qrPayload);
    buffer.writeln(
      'QRCODE ${JewelryLabelLayout.backQrLeftDots},'
      '${JewelryLabelLayout.backQrTopDots},'
      'M,${JewelryLabelLayout.backQrCellDots},A,0,"$qrEscaped"',
    );

    if (data.hasBackSize) {
      _textEmphasis(
        buffer,
        JewelryLabelLayout.backTextLeftDots,
        JewelryLabelLayout.backRotatedSizeYDots,
        data.backRotatedSizeLine,
        font: '4',
        rotation: JewelryLabelLayout.tsplRotate90,
      );
    }

    buffer.writeln('PRINT 1,1');
    return buffer.toString();
  }

  static void _text(
    StringBuffer buffer,
    int xDots,
    int yDots,
    String text, {
    String font = '2',
    int xMul = 1,
    int yMul = 1,
    int rotation = 0,
  }) {
    if (text.trim().isEmpty) return;
    final escaped = _escapeTspl(text);
    buffer.writeln(
      'TEXT $xDots,$yDots,"$font",$rotation,$xMul,$yMul,"$escaped"',
    );
  }

  /// Двойной проход + крупный шрифт для контраста на термоленте.
  static void _textEmphasis(
    StringBuffer buffer,
    int xDots,
    int yDots,
    String text, {
    String font = '3',
    int rotation = 0,
  }) {
    _text(buffer, xDots, yDots, text, font: font, rotation: rotation);
    _text(
      buffer,
      xDots + 1,
      yDots,
      text,
      font: font,
      rotation: rotation,
    );
  }

  static String _escapeTspl(String raw) {
    return raw.replaceAll('"', "'").replaceAll('\n', ' ').trim();
  }
}