import 'dart:math';

import '../../../../core/utils/jewelry_metal_category.dart';
import '../../../../shared/models/product_item.dart';

/// Перемешивание с чередованием золота и серебра (остальное — в конце).
List<ProductItem> interleaveJewelryMetals(
  List<ProductItem> items, {
  Random? random,
}) {
  if (items.length <= 1) return List<ProductItem>.from(items);

  final rng = random ?? Random();
  final gold = <ProductItem>[];
  final silver = <ProductItem>[];
  final other = <ProductItem>[];

  for (final item in items) {
    switch (classifyJewelryMetalCategory(metal: item.metal)) {
      case JewelryMetalCategory.gold:
        gold.add(item);
      case JewelryMetalCategory.silver:
        silver.add(item);
      case JewelryMetalCategory.other:
        other.add(item);
    }
  }

  gold.shuffle(rng);
  silver.shuffle(rng);
  other.shuffle(rng);

  final out = <ProductItem>[];
  var gi = 0;
  var si = 0;
  var pickGold = rng.nextBool();

  while (gi < gold.length || si < silver.length) {
    if (pickGold && gi < gold.length) {
      out.add(gold[gi++]);
    } else if (!pickGold && si < silver.length) {
      out.add(silver[si++]);
    } else if (gi < gold.length) {
      out.add(gold[gi++]);
    } else if (si < silver.length) {
      out.add(silver[si++]);
    }
    pickGold = !pickGold;
  }
  out.addAll(other);
  return out;
}