import 'package:flutter/material.dart';

import '../utils/jewelry_metal_category.dart';

/// Ледяно-золотая палитра новогодней витрины.
abstract final class SeasonalPalette {
  static const Color storefrontGradientStart = Color(0xFFE4EFF9);
  static const Color storefrontGradientMid = Color(0xFFF5F9FD);
  static const Color storefrontGradientEnd = Color(0xFFDAE8F6);

  static const Color headingSapphire = Color(0xFF13294B);
  static const Color cardFill = Color(0xE6FFFFFF);
  static const Color cardIceBorder = Color(0xFFD5E5F4);

  static const Color navBarBackground = Color(0xFFEDF4FB);
  static const Color navBarInactive = Color(0xFF7A92AD);
  static const Color navBarActiveGold = Color(0xFFC59534);

  static const Color goldButtonStart = Color(0xFFE9C872);
  static const Color goldButtonEnd = Color(0xFFC59534);
  static const Color goldButtonText = Color(0xFF1E170A);

  static const Color silverButtonStart = Color(0xFFE6EDF5);
  static const Color silverButtonEnd = Color(0xFFB2C3D6);
  static const Color silverButtonText = Color(0xFF13294B);

  static const Color otherButtonStart = Color(0xFFB8D4EF);
  static const Color otherButtonEnd = Color(0xFF6E94BE);
  static const Color otherButtonText = Color(0xFF13294B);

  static const Color storyGoldRingStart = Color(0xFFE9C872);
  static const Color storyGoldRingEnd = Color(0xFFC59534);
  static const Color storyInnerCircle = Color(0xFFDAE8F6);

  static const Color promoGradientStart = Color(0xFF1A3A5C);
  static const Color promoGradientMid = Color(0xFF2E5578);
  static const Color promoGradientEnd = Color(0xFF9BB4CE);

  static const LinearGradient storefrontBackground = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      storefrontGradientStart,
      storefrontGradientMid,
      storefrontGradientEnd,
    ],
  );

  static LinearGradient purchaseGradient(JewelryMetalCategory category) {
    switch (category) {
      case JewelryMetalCategory.gold:
        return const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [goldButtonStart, goldButtonEnd],
        );
      case JewelryMetalCategory.silver:
        return const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [silverButtonStart, silverButtonEnd],
        );
      case JewelryMetalCategory.other:
        return const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [otherButtonStart, otherButtonEnd],
        );
    }
  }

  static Color purchaseLabelColor(JewelryMetalCategory category) {
    switch (category) {
      case JewelryMetalCategory.gold:
        return goldButtonText;
      case JewelryMetalCategory.silver:
        return silverButtonText;
      case JewelryMetalCategory.other:
        return otherButtonText;
    }
  }
}