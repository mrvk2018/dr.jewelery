import 'dart:math' as math;
import 'dart:typed_data';

import 'package:barcode/barcode.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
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

  static pw.Widget _frontRow2Band({
    required JewelryLabelData data,
    required pw.Font bold,
    required double leftX,
  }) {
    final fontSize = JewelryLabelLayout.fontRow2CombinedPt;
    pw.TextStyle style() => pw.TextStyle(
          font: bold,
          fontSize: fontSize,
          lineSpacing: JewelryLabelLayout.pdfLineSpacing,
          color: PdfColors.black,
          fontWeight: pw.FontWeight.bold,
        );

    pw.Widget labelText(
      String text, {
      pw.TextAlign align = pw.TextAlign.left,
    }) {
      return pw.Text(
        text,
        style: style(),
        maxLines: 1,
        softWrap: false,
        overflow: pw.TextOverflow.clip,
        textAlign: align,
      );
    }

    late final pw.Widget rowContent;
    if (data.hasRow2Both) {
      rowContent = pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.Flexible(child: labelText(data.row2LeftLine)),
          labelText('•'),
          pw.Flexible(
            child: pw.Align(
              alignment: pw.Alignment.centerRight,
              child: labelText(data.row2RightLine, align: pw.TextAlign.right),
            ),
          ),
        ],
      );
    } else if (data.hasRow2Left) {
      rowContent = pw.Align(
        alignment: pw.Alignment.centerLeft,
        child: labelText(data.row2LeftLine),
      );
    } else {
      rowContent = pw.Align(
        alignment: pw.Alignment.centerRight,
        child: labelText(data.row2RightLine, align: pw.TextAlign.right),
      );
    }

    return pw.Positioned(
      left: JewelryLabelLayout.mm(leftX),
      top: JewelryLabelLayout.mm(JewelryLabelLayout.frontRow2SizeYMm),
      child: pw.SizedBox(
        width: JewelryLabelLayout.mm(
          JewelryLabelLayout.frontRow2CombinedWidthMm,
        ),
        height: JewelryLabelLayout.mm(
          JewelryLabelLayout.frontRow2BandHeightMm,
        ),
        child: pw.FittedBox(
          fit: pw.BoxFit.scaleDown,
          alignment: pw.Alignment.center,
          child: pw.SizedBox(
            width: JewelryLabelLayout.mm(
              JewelryLabelLayout.frontRow2CombinedWidthMm,
            ),
            child: rowContent,
          ),
        ),
      ),
    );
  }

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
          required double heightMm,
          required String text,
          required pw.Font font,
          required double fontSize,
          int maxLines = 1,
          pw.TextAlign align = pw.TextAlign.left,
          bool fitDown = false,
          pw.Alignment fittedAlignment = pw.Alignment.centerLeft,
        }) {
          if (text.trim().isEmpty) return pw.SizedBox();
          final style = pw.TextStyle(
            font: font,
            fontSize: fontSize,
            lineSpacing: JewelryLabelLayout.pdfLineSpacing,
            color: PdfColors.black,
            fontWeight: pw.FontWeight.bold,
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
                  alignment: fittedAlignment,
                  child: textWidget,
                )
              : textWidget;
          return pw.Positioned(
            left: JewelryLabelLayout.mm(xMm),
            top: JewelryLabelLayout.mm(yMm),
            child: pw.SizedBox(
              width: JewelryLabelLayout.mm(widthMm),
              height: JewelryLabelLayout.mm(heightMm),
              child: child,
            ),
          );
        }

        final leftX = JewelryLabelLayout.frontContentLeftMm;
        final fullW = JewelryLabelLayout.frontFullContentWidthMm;

        final children = <pw.Widget>[
          textAt(
            xMm: leftX,
            yMm: JewelryLabelLayout.frontRow1YMm,
            widthMm: JewelryLabelLayout.frontRow1ContentWidthMm,
            heightMm: JewelryLabelLayout.frontRow1BandHeightMm,
            text: data.category,
            font: bold,
            fontSize: JewelryLabelLayout.fontCategoryPt,
            fitDown: true,
          ),
          if (data.hasRow2Combined)
            _frontRow2Band(data: data, bold: bold, leftX: leftX),
          textAt(
            xMm: leftX,
            yMm: JewelryLabelLayout.frontRow3PriceYMm,
            widthMm: JewelryLabelLayout.frontRow3PriceWidthMm,
            heightMm: JewelryLabelLayout.frontRow3BandHeightMm,
            text: data.showroomPriceLine,
            font: bold,
            fontSize: JewelryLabelLayout.fontPricePt,
            fitDown: true,
            fittedAlignment: pw.Alignment.centerLeft,
          ),
          ...[
            for (var i = 0; i < data.frontInsertLines.length; i++)
              textAt(
                xMm: leftX,
                yMm: JewelryLabelLayout.frontRow4InsertYMm +
                    i * JewelryLabelLayout.frontInsertLine2OffsetMm,
                widthMm: fullW,
                heightMm: JewelryLabelLayout.frontRow4BandHeightMm,
                text: data.frontInsertLines[i],
                font: bold,
                fontSize: JewelryLabelLayout.fontInsertPt,
                maxLines: 1,
                fitDown: true,
              ),
          ],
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
                          color: PdfColors.black,
                          fontWeight: pw.FontWeight.bold,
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