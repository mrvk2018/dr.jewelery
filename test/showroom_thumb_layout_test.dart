import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jewelry_sunlight_store/features/admin/presentation/pages/jewelry_admin_dashboard.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  double thumbFor(double width) => (width * 0.13).clamp(44.0, 54.0).toDouble();

  const sample = <Map<String, dynamic>>[
    {
      'id': '1',
      'sku': 'RG-18K-0001842',
      'metal': 'Белое золото 18K',
      'insert': 'Бриллиант 0.30 ct, сапфир, изумруд, длинная строка вставки',
      'name': 'Серьги длинные вертикальные с цепочкой и подвеской',
      'sale_price': 1250000,
      'store_location': 'ICN',
      'stock_quantity': 1,
    },
    {
      'id': '2',
      'sku': 'CH-925-77',
      'metal': 'Серебро 925',
      'insert': 'Без вставок',
      'name': 'Цепь якорная',
      'sale_price': 89000,
      'store_location': 'ANS',
      'stock_quantity': 1,
    },
  ];

  Future<void> pumpSurface(
    WidgetTester tester,
    Size size,
    Widget child,
  ) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox.fromSize(size: size, child: child),
        ),
      ),
    );
  }

  testWidgets('thumbnail is a square contain frame at phone and desktop widths',
      (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const widths = <double>[360, 400, 430, 700, 768, 1366, 1920];
    for (final width in widths) {
      final height = width >= 1366 ? (width == 1366 ? 768.0 : 1080.0) : 900.0;
      await pumpSurface(
        tester,
        Size(width, height),
        Center(child: debugShowroomTableThumb()),
      );

      final thumb = thumbFor(width);
      final box = find.byType(DecoratedBox);
      expect(tester.getSize(box), Size(thumb, thumb));

      final decoration =
          tester.widget<DecoratedBox>(box).decoration as BoxDecoration;
      expect(decoration.color, Colors.white);
      expect(decoration.borderRadius, BorderRadius.circular(8));
      final border = decoration.border! as Border;
      expect(border.top.color, Colors.black12);

      expect(
        tester.widget<Padding>(find.byType(Padding)).padding,
        const EdgeInsets.all(2),
      );
      expect(tester.takeException(), isNull);
    }

    await pumpSurface(
      tester,
      const Size(390, 844),
      Center(
        child: debugShowroomTableThumb(url: 'https://example.test/earring.jpg'),
      ),
    );
    expect(tester.widget<Image>(find.byType(Image)).fit, BoxFit.contain);
    await tester.pump();
    tester.takeException();
  });

  testWidgets('showroom table rows fit the thumbnail on phone, tablet and desktop',
      (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const surfaces = <Size>[
      Size(360, 800),
      Size(430, 932),
      Size(700, 900),
      Size(768, 1024),
      Size(1366, 768),
      Size(1920, 1080),
    ];

    for (final size in surfaces) {
      await pumpSurface(
        tester,
        size,
        debugShowroomProductTable(sample),
      );

      final thumb = thumbFor(size.width);
      final rows = find.descendant(
        of: find.byType(ListView),
        matching: find.byWidgetPredicate(
          (widget) => widget is Material && widget.type == MaterialType.canvas,
        ),
      );
      expect(rows, findsNWidgets(sample.length));
      for (final row in rows.evaluate()) {
        expect(tester.getSize(find.byWidget(row.widget)).height, thumb + 8);
      }
      expect(find.byType(DecoratedBox), findsWidgets);
      expect(tester.takeException(), isNull);
    }
  });
}
