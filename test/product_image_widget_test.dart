import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jewelry_sunlight_store/shared/models/product_item.dart';
import 'package:jewelry_sunlight_store/shared/widgets/product_image.dart';

ProductItem _sampleProduct() {
  return ProductItem(
    id: 'p1',
    sku: 'SKU-1',
    stockQuantity: 1,
    name: const {'ru': 'Кольцо с бриллиантом'},
    description: const {'ru': 'Описание'},
    metal: 'Белое золото',
    insert: 'Бриллиант',
    category: 'Кольца',
    salePrice: 1200000,
    oldPrice: 1500000,
    discountPercent: 20,
    imageUrl: 'https://example.test/product.webp',
    images: const ['https://example.test/product.webp'],
    availableSizes: const [16.5],
    weightGrams: 3.2,
  );
}

void main() {
  testWidgets('ProductImage uses light frame and gapless Image for network URL',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 180,
            height: 180,
            child: ProductImage(
              product: _sampleProduct(),
              memCacheWidth: 500,
              showLoadingSpinner: false,
            ),
          ),
        ),
      ),
    );

    final frame = find.byWidgetPredicate(
      (widget) =>
          widget is ColoredBox && widget.color == ProductImage.imageBackground,
    );
    expect(frame, findsWidgets);
    expect(find.byType(CachedNetworkImage), findsOneWidget);

    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('ProductImage placeholder stays on light background without URL',
      (tester) async {
    final product = _sampleProduct().copyWith(imageUrl: null, images: const []);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(width: 120, height: 120, child: ProductImage(product: product)),
        ),
      ),
    );
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is ColoredBox && widget.color == ProductImage.imageBackground,
      ),
      findsWidgets,
    );
  });
}