import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../domain/jewelry_label_data.dart';
import '../../domain/jewelry_label_layout.dart';

const Color _labelInk = Color(0xFF000000);

/// Превью гантельки 60×12 mm (лицо слева · перемычка · оборот справа).
class JewelryLabelPreview extends StatelessWidget {
  const JewelryLabelPreview({
    super.key,
    required this.data,
    this.scale = 6.0,
    this.showCutGuides = true,
  });

  final JewelryLabelData data;
  final double scale;
  final bool showCutGuides;

  static const double _mmToPreviewPx = 3.2;

  @override
  Widget build(BuildContext context) {
    final width = JewelryLabelLayout.labelWidthMm * _mmToPreviewPx * scale;
    final height = JewelryLabelLayout.labelHeightMm * _mmToPreviewPx * scale;
    double mmPx(double mm) => mm * _mmToPreviewPx * scale;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Гантелька · 60×12 mm (лицо слева)',
          style: Theme.of(context).textTheme.labelMedium,
        ),
        const SizedBox(height: 8),
        SelectableText(
          'QR: ${data.qrPayload.isEmpty ? '—' : data.qrPayload}',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontFamily: 'monospace',
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
        ),
        const SizedBox(height: 6),
        Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: AppColors.border),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              if (showCutGuides) ...[
                Positioned(
                  left: mmPx(JewelryLabelLayout.leftCutLineMm),
                  top: 0,
                  bottom: 0,
                  child: _verticalCutGuide(),
                ),
                Positioned(
                  left: mmPx(JewelryLabelLayout.rightCutLineMm),
                  top: 0,
                  bottom: 0,
                  child: _verticalCutGuide(),
                ),
                Positioned(
                  left: mmPx(JewelryLabelLayout.bridgeLeftMm),
                  top: 0,
                  width: mmPx(
                    JewelryLabelLayout.bridgeRightMm -
                        JewelryLabelLayout.bridgeLeftMm,
                  ),
                  height: height,
                  child: ColoredBox(color: Colors.grey.shade100),
                ),
              ],
              ..._frontEarLayers(data, scale, mmPx),
              ..._backEarLayers(data, scale, mmPx),
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _frontEarLayers(
    JewelryLabelData data,
    double scale,
    double Function(double mm) mmPx,
  ) {
    final layers = <Widget>[];

    Widget line(
      String text, {
      required double fontPt,
      TextAlign align = TextAlign.left,
    }) {
      return Text(
        text,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.clip,
        textAlign: align,
        style: TextStyle(
          fontSize: fontPt * scale / 6,
          height: JewelryLabelLayout.textLineHeight,
          fontWeight: FontWeight.w700,
          color: _labelInk,
        ),
      );
    }

    void addAt(double xMm, double yMm, double wMm, double hMm, Widget child) {
      layers.add(
        Positioned(
          left: mmPx(xMm),
          top: mmPx(yMm),
          width: mmPx(wMm),
          height: mmPx(hMm),
          child: child,
        ),
      );
    }

    final leftX = JewelryLabelLayout.frontContentLeftMm;
    final fullW = JewelryLabelLayout.frontFullContentWidthMm;

    addAt(
      leftX,
      JewelryLabelLayout.frontRow1YMm,
      JewelryLabelLayout.frontRow1ContentWidthMm,
      JewelryLabelLayout.frontRow1BandHeightMm,
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: line(
          data.category,
          fontPt: JewelryLabelLayout.fontCategoryPt,
        ),
      ),
    );

    if (data.hasRow2Combined) {
      final row2Font = JewelryLabelLayout.fontRow2CombinedPt;
      Widget row2Content;
      if (data.hasRow2Both) {
        row2Content = Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Flexible(
              child: line(data.row2LeftLine, fontPt: row2Font),
            ),
            line('•', fontPt: row2Font),
            Flexible(
              child: line(
                data.row2RightLine,
                fontPt: row2Font,
                align: TextAlign.right,
              ),
            ),
          ],
        );
      } else if (data.hasRow2Left) {
        row2Content = Align(
          alignment: Alignment.centerLeft,
          child: line(data.row2LeftLine, fontPt: row2Font),
        );
      } else {
        row2Content = Align(
          alignment: Alignment.centerRight,
          child: line(
            data.row2RightLine,
            fontPt: row2Font,
            align: TextAlign.right,
          ),
        );
      }

      addAt(
        leftX,
        JewelryLabelLayout.frontRow2SizeYMm,
        JewelryLabelLayout.frontRow2CombinedWidthMm,
        JewelryLabelLayout.frontRow2BandHeightMm,
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.center,
          child: SizedBox(
            width: mmPx(JewelryLabelLayout.frontRow2CombinedWidthMm),
            child: row2Content,
          ),
        ),
      );
    }

    addAt(
      leftX,
      JewelryLabelLayout.frontRow3PriceYMm,
      JewelryLabelLayout.frontRow3PriceWidthMm,
      JewelryLabelLayout.frontRow3BandHeightMm,
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: line(
          data.showroomPriceLine,
          fontPt: JewelryLabelLayout.fontPricePt,
        ),
      ),
    );

    final insertLines = data.frontInsertLines;
    for (var i = 0; i < insertLines.length; i++) {
      addAt(
        leftX,
        JewelryLabelLayout.frontRow4InsertYMm +
            i * JewelryLabelLayout.frontInsertLine2OffsetMm,
        fullW,
        JewelryLabelLayout.frontRow4BandHeightMm,
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: line(
            insertLines[i],
            fontPt: JewelryLabelLayout.fontInsertPt,
          ),
        ),
      );
    }

    return layers;
  }

  List<Widget> _backEarLayers(
    JewelryLabelData data,
    double scale,
    double Function(double mm) mmPx,
  ) {
    final qrSide = mmPx(JewelryLabelLayout.backQrSizeMm);

    final layers = <Widget>[
      Positioned(
        left: mmPx(JewelryLabelLayout.backQrLeftMm),
        top: mmPx(JewelryLabelLayout.backQrTopMm),
        width: qrSide,
        height: qrSide,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border.all(color: Colors.black26),
          ),
          child: Center(
            child: Icon(Icons.qr_code_2, size: qrSide * 0.85),
          ),
        ),
      ),
    ];

    if (data.hasBackSize) {
      layers.add(
        Positioned(
          left: mmPx(JewelryLabelLayout.backTextLeftMm),
          top: mmPx(JewelryLabelLayout.backRotatedSizeTopYMm),
          width: mmPx(JewelryLabelLayout.backTextWidthMm),
          height: mmPx(JewelryLabelLayout.backRotatedSizeZoneHeightMm),
          child: Center(
            child: Transform.rotate(
              angle: -math.pi / 2,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  data.backRotatedSizeLine,
                  maxLines: 1,
                  softWrap: false,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize:
                        JewelryLabelLayout.fontBackRotatedSizePt * scale / 6,
                    fontWeight: FontWeight.w700,
                    color: _labelInk,
                    height: 1,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return layers;
  }

  Widget _verticalCutGuide() => LayoutBuilder(
        builder: (context, constraints) {
          return CustomPaint(
            size: Size(1, constraints.maxHeight),
            painter: _DashedLinePainter(axis: Axis.vertical),
          );
        },
      );
}

class _DashedLinePainter extends CustomPainter {
  const _DashedLinePainter({this.axis = Axis.horizontal});

  final Axis axis;

  @override
  void paint(Canvas canvas, Size size) {
    const dash = 3.0;
    final paint = Paint()
      ..color = Colors.red.withValues(alpha: 0.45)
      ..strokeWidth = 0.8;

    if (axis == Axis.horizontal) {
      var x = 0.0;
      while (x < size.width) {
        canvas.drawLine(Offset(x, 0), Offset(x + dash, 0), paint);
        x += dash * 2;
      }
      return;
    }

    var y = 0.0;
    while (y < size.height) {
      canvas.drawLine(Offset(0, y), Offset(0, y + dash), paint);
      y += dash * 2;
    }
  }

  @override
  bool shouldRepaint(covariant _DashedLinePainter oldDelegate) =>
      oldDelegate.axis != axis;
}