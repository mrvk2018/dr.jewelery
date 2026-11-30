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

    _text(
      buffer,
      JewelryLabelLayout.textOriginXDots,
      JewelryLabelLayout.frontCategoryYDots,
      data.category,
      font: '2',
      xMul: 1,
      yMul: 1,
    );

    _text(
      buffer,
      JewelryLabelLayout.textOriginXDots,
      JewelryLabelLayout.frontWeightYDots,
      data.weightLine,
      font: '3',
      xMul: 1,
      yMul: 1,
    );

    if (data.hasBackSize) {
      _text(
        buffer,
        JewelryLabelLayout.frontSizeColumnXDots,
        JewelryLabelLayout.frontSizeYDots,
        data.frontSizeLine,
        font: '3',
        xMul: 1,
        yMul: 2,
      );
    }

    _text(
      buffer,
      JewelryLabelLayout.textOriginXDots,
      JewelryLabelLayout.frontPriceYDots,
      data.showroomPriceLine,
      font: '4',
      xMul: 1,
      yMul: 1,
    );

    if (data.hasFrontInsert) {
      _text(
        buffer,
        JewelryLabelLayout.textOriginXDots,
        JewelryLabelLayout.frontInsertYDots,
        data.frontInsertsLine,
        font: '2',
        xMul: 1,
        yMul: 1,
      );
    }

    final qrEscaped = _escapeTspl(data.qrPayload);
    buffer.writeln(
      'QRCODE ${JewelryLabelLayout.backQrLeftDots},'
      '${JewelryLabelLayout.backQrTopDots},'
      'M,${JewelryLabelLayout.backQrCellDots},A,0,"$qrEscaped"',
    );

    if (data.hasBackSize) {
      _text(
        buffer,
        JewelryLabelLayout.backRotatedSizeXDots,
        JewelryLabelLayout.backRotatedSizeYDots,
        data.backRotatedSizeLine,
        font: '4',
        xMul: 1,
        yMul: 1,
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

  static String _escapeTspl(String raw) {
    return raw.replaceAll('"', "'").replaceAll('\n', ' ').trim();
  }
}