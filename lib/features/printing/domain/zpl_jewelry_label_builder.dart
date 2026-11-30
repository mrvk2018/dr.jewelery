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

    _line(
      buffer,
      JewelryLabelLayout.textOriginXDots,
      JewelryLabelLayout.frontCategoryYDots,
      data.category,
      16,
    );

    _line(
      buffer,
      JewelryLabelLayout.textOriginXDots,
      JewelryLabelLayout.frontWeightYDots,
      data.weightLine,
      18,
    );

    if (data.hasBackSize) {
      _line(
        buffer,
        JewelryLabelLayout.frontSizeColumnXDots,
        JewelryLabelLayout.frontSizeYDots,
        data.frontSizeLine,
        22,
      );
    }

    _line(
      buffer,
      JewelryLabelLayout.textOriginXDots,
      JewelryLabelLayout.frontPriceYDots,
      data.showroomPriceLine,
      24,
    );

    if (data.hasFrontInsert) {
      _line(
        buffer,
        JewelryLabelLayout.textOriginXDots,
        JewelryLabelLayout.frontInsertYDots,
        data.frontInsertsLine,
        14,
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
        '^FO${JewelryLabelLayout.backRotatedSizeXDots},'
        '${JewelryLabelLayout.backRotatedSizeYDots}'
        '^A0R,22,20'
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

  static String _escapeZpl(String raw) {
    return raw
        .replaceAll('^', ' ')
        .replaceAll('~', ' ')
        .replaceAll('\n', ' ')
        .trim();
  }
}