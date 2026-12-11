import 'dart:math';

import '../../../../core/utils/jewelry_metal_category.dart';
import '../../../../shared/models/product_item.dart';

/// Ключ визуальной/модельной похожести (одинаковое фото или одна модель).
String modelSimilarityKey(ProductItem item) => _modelSimilarityKey(item);

String _modelSimilarityKey(ProductItem item) {
  final primaryUrl = _primaryImageUrl(item);
  if (primaryUrl != null) {
    return 'img:${_normalizedImageFileKey(primaryUrl)}';
  }
  final cat = item.category.trim().toLowerCase();
  final name = _normalizedModelNameText(item);
  return 'model:$cat|$name';
}

String? _primaryImageUrl(ProductItem item) {
  final direct = item.imageUrl?.trim();
  if (direct != null && direct.isNotEmpty) return direct;
  if (item.images.isNotEmpty) {
    final first = item.images.first.trim();
    if (first.isNotEmpty) return first;
  }
  return null;
}

String _normalizedImageFileKey(String url) {
  final withoutQuery = url.split('?').first.split('#').first;
  final uri = Uri.tryParse(withoutQuery);
  final path = uri != null && uri.path.isNotEmpty ? uri.path : withoutQuery;
  final segments = path.split('/').where((s) => s.isNotEmpty).toList();
  final file = segments.isEmpty ? path : segments.last;
  return file.toLowerCase();
}

String _normalizedModelNameText(ProductItem item) {
  final raw = item.name['ru'] ??
      item.name['ko'] ??
      (item.name.isNotEmpty ? item.name.values.first : item.sku);
  var s = raw.trim().toLowerCase();
  s = s.replaceAll(
    RegExp(
      r'\d+([.,]\d+)?\s*(г|гр|грамм|g|mm|см|cm|мм|%)',
      caseSensitive: false,
    ),
    ' ',
  );
  s = s.replaceAll(RegExp(r'\b\d+([.,]\d+)?\b'), ' ');
  s = s.replaceAll(RegExp(r'\s+'), ' ').trim();
  return s.isEmpty ? item.sku.trim().toLowerCase() : s;
}

String _categoryKey(ProductItem item) => item.category.trim().toLowerCase();

JewelryMetalCategory _metalOf(ProductItem item) =>
    classifyJewelryMetalCategory(metal: item.metal);

/// Перемешивание: раунды по одной модели, чередование металлов и категорий.
List<ProductItem> interleaveJewelryMetals(
  List<ProductItem> items, {
  Random? random,
}) {
  if (items.isEmpty) return const [];
  if (items.length == 1) return List<ProductItem>.from(items);

  final rng = random ?? Random();
  final shuffled = List<ProductItem>.from(items)..shuffle(rng);

  final modelQueues = <String, List<ProductItem>>{};
  for (final item in shuffled) {
    modelQueues.putIfAbsent(_modelSimilarityKey(item), () => []).add(item);
  }

  final out = <ProductItem>[];
  ProductItem? lastPlaced;

  while (modelQueues.values.any((q) => q.isNotEmpty)) {
    final round = <ProductItem>[];
    final emptyKeys = <String>[];

    for (final entry in modelQueues.entries) {
      final queue = entry.value;
      if (queue.isEmpty) {
        emptyKeys.add(entry.key);
        continue;
      }
      round.add(queue.removeAt(0));
    }
    for (final key in emptyKeys) {
      modelQueues.remove(key);
    }
    if (round.isEmpty) break;

    final ordered = _orderRound(
      round,
      rng: rng,
      anchor: lastPlaced,
    );
    out.addAll(ordered);
    lastPlaced = out.last;
  }

  return out;
}

List<ProductItem> _orderRound(
  List<ProductItem> items, {
  required Random rng,
  ProductItem? anchor,
}) {
  if (items.length <= 1) return List<ProductItem>.from(items);

  final remaining = List<ProductItem>.from(items);
  final result = <ProductItem>[];
  var last = anchor;

  while (remaining.isNotEmpty) {
    final pick = _pickNextItem(
      remaining,
      last: last,
      rng: rng,
    );
    remaining.remove(pick);
    result.add(pick);
    last = pick;
  }
  return result;
}

ProductItem _pickNextItem(
  List<ProductItem> remaining, {
  required ProductItem? last,
  required Random rng,
}) {
  final preferMetal = _preferredNextMetal(last, rng);

  int score(ProductItem item) {
    var s = rng.nextInt(3);
    final metal = _metalOf(item);

    if (preferMetal != null) {
      if (metal == preferMetal) {
        s += 120;
      } else if (metal == JewelryMetalCategory.other) {
        s += 40;
      }
    } else if (metal == JewelryMetalCategory.other) {
      s += 25;
    }

    if (last != null) {
      if (_categoryKey(item) != _categoryKey(last)) s += 80;
      if (metal != _metalOf(last)) s += 50;
      if (_modelSimilarityKey(item) == _modelSimilarityKey(last)) s -= 10_000;
    }
    return s;
  }

  var bestScore = -0x7fffffff;
  final best = <ProductItem>[];
  for (final item in remaining) {
    final s = score(item);
    if (s > bestScore) {
      bestScore = s;
      best
        ..clear()
        ..add(item);
    } else if (s == bestScore) {
      best.add(item);
    }
  }
  return best[rng.nextInt(best.length)];
}

JewelryMetalCategory? _preferredNextMetal(ProductItem? last, Random rng) {
  if (last == null) {
    return rng.nextBool()
        ? JewelryMetalCategory.gold
        : JewelryMetalCategory.silver;
  }
  return switch (_metalOf(last)) {
    JewelryMetalCategory.gold => JewelryMetalCategory.silver,
    JewelryMetalCategory.silver => JewelryMetalCategory.gold,
    JewelryMetalCategory.other => rng.nextBool()
        ? JewelryMetalCategory.gold
        : JewelryMetalCategory.silver,
  };
}