import 'package:flutter/material.dart';

import '../utils/jewelry_metal_category.dart';
import 'app_colors.dart';
import 'app_typography.dart';
import 'seasonal_palette.dart';
import 'seasonal_theme_controller.dart';

/// Кнопка покупки / «В корзину» с классическим или новогодним оформлением по металлу.
class JewelryPurchaseButton extends StatelessWidget {
  const JewelryPurchaseButton({
    super.key,
    required this.label,
    required this.onPressed,
    required this.metal,
    this.height = 34,
    this.borderRadius = 8,
    this.textStyle,
    this.useAccentClassic = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final String? metal;
  final double height;
  final double borderRadius;
  final TextStyle? textStyle;
  final bool useAccentClassic;

  @override
  Widget build(BuildContext context) {
    final newYear = SeasonalThemeScope.isNewYear(context);
    final enabled = onPressed != null;

    if (!newYear) {
      final bg =
          useAccentClassic ? AppColors.accent : AppColors.primary;
      final fg =
          useAccentClassic ? AppColors.textOnAccent : AppColors.textOnPrimary;
      return SizedBox(
        height: height,
        width: double.infinity,
        child: ElevatedButton(
          onPressed: onPressed,
          style: ElevatedButton.styleFrom(
            backgroundColor: bg,
            foregroundColor: fg,
            elevation: 0,
            padding: EdgeInsets.zero,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(borderRadius),
            ),
            textStyle: textStyle ?? AppTypography.productCartButton,
          ),
          child: Text(label),
        ),
      );
    }

    final category = classifyJewelryMetalCategory(metal: metal);
    final gradient = SeasonalPalette.purchaseGradient(category);
    final labelColor = SeasonalPalette.purchaseLabelColor(category);

    return SizedBox(
      height: height,
      width: double.infinity,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: enabled ? gradient : null,
          color: enabled ? null : SeasonalPalette.cardIceBorder,
          borderRadius: BorderRadius.circular(borderRadius),
          boxShadow: enabled
              ? [
                  BoxShadow(
                    color: SeasonalPalette.headingSapphire.withValues(alpha: 0.12),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onPressed,
            borderRadius: BorderRadius.circular(borderRadius),
            child: Center(
              child: Text(
                label,
                style: (textStyle ?? AppTypography.productCartButton).copyWith(
                  color: enabled
                      ? labelColor
                      : labelColor.withValues(alpha: 0.45),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}