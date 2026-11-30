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
  static pw.Font? _notoBold;

  static Future<pw.Font> _fontRegular() async {
    _notoRegular ??= pw.Font.ttf(
      await rootBundle.load('assets/fonts/NotoSans-Regular.ttf'),
    );
    return _notoRegular!;
  }

  static Future<pw.Font> _fontBold() async {
    _notoBold ??= pw.Font.ttf(
      await rootBundle.load('assets/fonts/NotoSans-Bold.ttf'),
    );
    return _notoBold!;
  }

  static Future<Uint8List> buildBytes(List<JewelryLabelData> labels) async {
    final regular = await _fontRegular();
    final bold = await _fontBold();
    final doc = pw.Document(
      theme: pw.ThemeData.withFont(base: regular, bold: bold),
    );
    for (final data in labels) {
      doc.addPage(_page(data, regular: regular, bold: bold));
    }
    return doc.save();
  }

  static Future<Uint8List> buildSingle(JewelryLabelData data) =>
      buildBytes([data]);

  static pw.Page _page(
    JewelryLabelData data, {
    required pw.Font regular,
    required pw.Font bold,
  }) {
    return pw.Page(
      pageFormat: JewelryLabelLayout.pageFormat,
      margin: pw.EdgeInsets.zero,
      build: (context) {
        pw.Widget textAt({
          required double xMm,
          required double yMm,
          required double widthMm,
          required String text,
          required pw.Font font,
          required double fontSize,
          int maxLines = 1,
          pw.TextAlign align = pw.TextAlign.left,
          bool fitDown = false,
        }) {
          if (text.trim().isEmpty) return pw.SizedBox();
          final style = pw.TextStyle(
            font: font,
            fontSize: fontSize,
            lineSpacing: JewelryLabelLayout.pdfLineSpacing,
          );
          final textWidget = pw.Text(
            text,
            style: style,
            maxLines: maxLines,
            softWrap: false,
            overflow: pw.TextOverflow.clip,
            textAlign: align,
          );
          final child = fitDown
              ? pw.FittedBox(
                  fit: pw.BoxFit.scaleDown,
                  alignment: align == pw.TextAlign.right
                      ? pw.Alignment.centerRight
                      : pw.Alignment.centerLeft,
                  child: textWidget,
                )
              : textWidget;
          return pw.Positioned(
            left: JewelryLabelLayout.mm(xMm),
            top: JewelryLabelLayout.mm(yMm),
            child: pw.SizedBox(
              width: JewelryLabelLayout.mm(widthMm),
              child: child,
            ),
          );
        }

        final leftX = JewelryLabelLayout.frontContentLeftMm;
        final leftW = JewelryLabelLayout.frontLeftColumnWidthMm;
        final sizeX = JewelryLabelLayout.frontSizeColumnLeftMm;
        final sizeW = JewelryLabelLayout.frontSizeColumnWidthMm;
        final fullW = JewelryLabelLayout.frontFullContentWidthMm;

        final children = <pw.Widget>[
          textAt(
            xMm: leftX,
            yMm: JewelryLabelLayout.frontCategoryYMm,
            widthMm: leftW,
            text: data.category,
            font: regular,
            fontSize: JewelryLabelLayout.fontCategoryPt,
            fitDown: true,
          ),
          textAt(
            xMm: leftX,
            yMm: JewelryLabelLayout.frontWeightYMm,
            widthMm: leftW,
            text: data.weightLine,
            font: bold,
            fontSize: JewelryLabelLayout.fontWeightPt,
            fitDown: true,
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
                child: pw.FittedBox(
                  fit: pw.BoxFit.scaleDown,
                  alignment: pw.Alignment.centerRight,
                  child: pw.Text(
                    data.frontSizeLine,
                    style: pw.TextStyle(
                      font: bold,
                      fontSize: JewelryLabelLayout.fontFrontSizePt,
                      lineSpacing: JewelryLabelLayout.pdfLineSpacing,
                    ),
                    maxLines: 1,
                    softWrap: false,
                    overflow: pw.TextOverflow.clip,
                    textAlign: pw.TextAlign.right,
                  ),
                ),
              ),
            ),
          textAt(
            xMm: leftX,
            yMm: JewelryLabelLayout.frontPriceYMm,
            widthMm: fullW,
            text: data.showroomPriceLine,
            font: bold,
            fontSize: JewelryLabelLayout.fontPricePt,
            fitDown: true,
          ),
          if (data.hasFrontInsert)
            textAt(
              xMm: leftX,
              yMm: JewelryLabelLayout.frontInsertYMm,
              widthMm: fullW,
              text: data.frontInsertsLine,
              font: regular,
              fontSize: JewelryLabelLayout.fontInsertPt,
              fitDown: true,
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
          children.add(
            pw.Positioned(
              left: JewelryLabelLayout.mm(JewelryLabelLayout.backTextLeftMm),
              top: JewelryLabelLayout.mm(JewelryLabelLayout.backRotatedSizeTopYMm),
              child: pw.SizedBox(
                width: JewelryLabelLayout.mm(JewelryLabelLayout.backTextWidthMm),
                height: JewelryLabelLayout.mm(
                  JewelryLabelLayout.backRotatedSizeZoneHeightMm,
                ),
                child: pw.Center(
                  child: pw.Transform.rotate(
                    angle: -math.pi / 2,
                    child: pw.FittedBox(
                      fit: pw.BoxFit.scaleDown,
                      child: pw.Text(
                        data.backRotatedSizeLine,
                        style: pw.TextStyle(
                          font: bold,
                          fontSize: JewelryLabelLayout.fontBackRotatedSizePt,
                        ),
                        maxLines: 1,
                        softWrap: false,
                        textAlign: pw.TextAlign.center,
                      ),
                    ),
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