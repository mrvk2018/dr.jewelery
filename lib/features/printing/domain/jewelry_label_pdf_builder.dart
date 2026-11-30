import 'dart:math' as math;
import 'dart:typed_data';

import 'package:barcode/barcode.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/widgets.dart' as pw;

import 'jewelry_label_data.dart';
import 'jewelry_label_layout.dart';

/// PDF гантельки: 60 × 12 mm, по одной странице на изделие.
abstract final class JewelryLabelPdfBuilder {
  static pw.Font? _notoRegular;

  static Future<pw.Font> _font() async {
    _notoRegular ??= pw.Font.ttf(
      await rootBundle.load('assets/fonts/NotoSans-Regular.ttf'),
    );
    return _notoRegular!;
  }

  static Future<Uint8List> buildBytes(List<JewelryLabelData> labels) async {
    final font = await _font();
    final doc = pw.Document(
      theme: pw.ThemeData.withFont(base: font, bold: font),
    );
    for (final data in labels) {
      doc.addPage(_page(data, font));
    }
    return doc.save();
  }

  static Future<Uint8List> buildSingle(JewelryLabelData data) =>
      buildBytes([data]);

  static pw.Page _page(JewelryLabelData data, pw.Font font) {
    return pw.Page(
      pageFormat: JewelryLabelLayout.pageFormat,
      margin: pw.EdgeInsets.zero,
      build: (context) {
        pw.Widget textAt({
          required double xMm,
          required double yMm,
          required double widthMm,
          required String text,
          required double fontSize,
          pw.FontWeight weight = pw.FontWeight.normal,
          int maxLines = 2,
          pw.TextAlign align = pw.TextAlign.left,
        }) {
          if (text.trim().isEmpty) return pw.SizedBox();
          return pw.Positioned(
            left: JewelryLabelLayout.mm(xMm),
            top: JewelryLabelLayout.mm(yMm),
            child: pw.SizedBox(
              width: JewelryLabelLayout.mm(widthMm),
              child: pw.Text(
                text,
                style: pw.TextStyle(
                  font: font,
                  fontSize: fontSize,
                  fontWeight: weight,
                  lineSpacing: JewelryLabelLayout.pdfLineSpacing,
                ),
                maxLines: maxLines,
                overflow: pw.TextOverflow.clip,
                textAlign: align,
              ),
            ),
          );
        }

        final leftX = JewelryLabelLayout.frontContentLeftMm;
        final leftW = JewelryLabelLayout.frontLeftColumnWidthMm;
        final sizeX = JewelryLabelLayout.frontSizeColumnLeftMm;
        final sizeW = JewelryLabelLayout.frontSizeColumnWidthMm;

        final children = <pw.Widget>[
          textAt(
            xMm: leftX,
            yMm: JewelryLabelLayout.frontCategoryYMm,
            widthMm: leftW,
            text: data.category,
            fontSize: JewelryLabelLayout.fontCategoryPt,
            weight: pw.FontWeight.bold,
            maxLines: 1,
          ),
          textAt(
            xMm: leftX,
            yMm: JewelryLabelLayout.frontWeightYMm,
            widthMm: leftW,
            text: data.weightLine,
            fontSize: JewelryLabelLayout.fontWeightPt,
            weight: pw.FontWeight.bold,
            maxLines: 1,
          ),
          if (data.hasBackSize)
            pw.Positioned(
              left: JewelryLabelLayout.mm(sizeX),
              top: JewelryLabelLayout.mm(JewelryLabelLayout.frontSizeBlockTopYMm),
              child: pw.SizedBox(
                width: JewelryLabelLayout.mm(sizeW),
                height: JewelryLabelLayout.mm(
                  JewelryLabelLayout.frontSizeBlockHeightMm,
                ),
                child: pw.Center(
                  child: pw.Text(
                    data.frontSizeLine,
                    style: pw.TextStyle(
                      font: font,
                      fontSize: JewelryLabelLayout.fontFrontSizePt,
                      fontWeight: pw.FontWeight.bold,
                      lineSpacing: JewelryLabelLayout.pdfLineSpacing,
                    ),
                    maxLines: 1,
                    overflow: pw.TextOverflow.clip,
                    textAlign: pw.TextAlign.right,
                  ),
                ),
              ),
            ),
          textAt(
            xMm: leftX,
            yMm: JewelryLabelLayout.frontPriceYMm,
            widthMm: JewelryLabelLayout.frontContentLeftMm +
                JewelryLabelLayout.frontLeftColumnWidthMm +
                JewelryLabelLayout.frontSizeColumnWidthMm -
                leftX,
            text: data.showroomPriceLine,
            fontSize: JewelryLabelLayout.fontPricePt,
            weight: pw.FontWeight.bold,
            maxLines: 1,
          ),
          if (data.hasFrontInsert)
            textAt(
              xMm: leftX,
              yMm: JewelryLabelLayout.frontInsertYMm,
              widthMm: leftW + sizeW,
              text: data.frontInsertsLine,
              fontSize: JewelryLabelLayout.fontInsertPt,
              maxLines: 1,
            ),
        ];

        final qrSize = JewelryLabelLayout.mm(JewelryLabelLayout.backQrSizeMm);

        children.add(
          pw.Positioned(
            left: JewelryLabelLayout.mm(JewelryLabelLayout.backQrLeftMm),
            top: JewelryLabelLayout.mm(JewelryLabelLayout.backQrTopMm),
            child: pw.SizedBox(
              width: qrSize,
              height: qrSize,
              child: pw.BarcodeWidget(
                barcode: Barcode.qrCode(),
                data: data.qrPayload,
                width: qrSize,
                height: qrSize,
                drawText: false,
              ),
            ),
          ),
        );

        if (data.hasBackSize) {
          final cx = JewelryLabelLayout.mm(JewelryLabelLayout.backRotatedSizeXMm);
          final cy = JewelryLabelLayout.mm(JewelryLabelLayout.backRotatedSizeYMm);
          children.add(
            pw.Positioned(
              left: cx,
              top: cy,
              child: pw.Transform.rotate(
                angle: -math.pi / 2,
                child: pw.Text(
                  data.backRotatedSizeLine,
                  style: pw.TextStyle(
                    font: font,
                    fontSize: JewelryLabelLayout.fontBackRotatedSizePt,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
            ),
          );
        }

        return pw.Stack(children: children);
      },
    );
  }
}