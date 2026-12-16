import 'package:flutter/material.dart';

import '../../../../core/extensions/context_extensions.dart';
import '../../application/cart_controller.dart';
import '../../../../core/l10n/cart_localizations.dart';
import '../../../../core/utils/product_size_utils.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/won_format.dart';
import '../../../../core/widgets/krw_text.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/models/product_item.dart';
import '../../../../shared/widgets/product_image.dart';
import '../../domain/models/cart_item.dart';
import '../../../product/presentation/widgets/product_size_selector.dart';

String? _cartItemSizeLabel(CartItem item) {
  final product = item.product;
  if (product == null) return null;
  if (item.selectedSizeAsDouble != null) {
    return formatSizeLabel(item.selectedSizeAsDouble!);
  }
  final label = productSizeDisplayLabel(
    sizeText: product.sizeText,
    availableSizes: product.availableSizes,
  );
  return label.isEmpty ? null : label;
}

/// Карточка товара в корзине.
class CartItemTile extends StatelessWidget {
  const CartItemTile({
    super.key,
    required this.item,
    required this.isSelected,
    required this.onSelectedChanged,
    required this.onRemove,
    required this.onIncrement,
    required this.onDecrement,
  });

  final CartItem item;
  final bool isSelected;
  final ValueChanged<bool?> onSelectedChanged;
  final VoidCallback onRemove;
  final VoidCallback onIncrement;
  final VoidCallback onDecrement;

  @override
  Widget build(BuildContext context) {
    final product = item.product;
    if (product == null) {
      return const SizedBox.shrink();
    }
    final languageCode = context.langCode;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Checkbox(
            value: isSelected,
            onChanged: onSelectedChanged,
            activeColor: AppColors.primary,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              width: 80,
              height: 80,
              child: ProductImage(
                product: product,
                placeholderIconSize: 36,
                memCacheWidth: 200,
                memCacheHeight: 200,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product.localizedName(languageCode),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.productName(),
                ),
                if (_cartItemSizeLabel(item) != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    cartTrFormat(
                      CartStringKeys.sizeLabel,
                      languageCode,
                      {'size': _cartItemSizeLabel(item)!},
                    ),
                    style: AppTypography.productMeta(),
                  ),
                ],
                if (item.isUnavailable) ...[
                  const SizedBox(height: 6),
                  Text(
                    cartTr(CartStringKeys.unavailable, languageCode),
                    style: AppTypography.productMeta().copyWith(
                      color: AppColors.saleRed,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                KrwText(
                  amount: product.salePrice,
                  style: AppTypography.price(
                    fontSize: 16,
                    color: AppColors.saleRed,
                    fontWeight: FontWeight.w700,
                  ),
                  digitStyle: AppTypography.price(
                    fontSize: 16,
                    color: AppColors.saleRed,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                _CartQtyStepper(
                  quantity: item.quantity,
                  canIncrement: item.quantity < product.stockQuantity,
                  onIncrement: onIncrement,
                  onDecrement: onDecrement,
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onRemove,
            icon: const Icon(Icons.delete_outline_rounded),
            color: AppColors.saleRed,
          ),
        ],
      ),
    );
  }
}

/// Блок промокода и списания бонусов.
class _CartQtyStepper extends StatelessWidget {
  const _CartQtyStepper({
    required this.quantity,
    required this.canIncrement,
    required this.onIncrement,
    required this.onDecrement,
  });

  final int quantity;
  final bool canIncrement;
  final VoidCallback onIncrement;
  final VoidCallback onDecrement;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 32,
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _QtyIconButton(
            icon: Icons.remove_rounded,
            onTap: onDecrement,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text(
              '$quantity',
              style: AppTypography.caption(fontWeight: FontWeight.w700)
                  .copyWith(fontSize: 13),
            ),
          ),
          _QtyIconButton(
            icon: Icons.add_rounded,
            onTap: canIncrement ? onIncrement : null,
          ),
        ],
      ),
    );
  }
}

class _QtyIconButton extends StatelessWidget {
  const _QtyIconButton({
    required this.icon,
    required this.onTap,
  });

  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: SizedBox(
        width: 32,
        height: 32,
        child: Icon(
          icon,
          size: 16,
          color: enabled ? AppColors.textPrimary : AppColors.border,
        ),
      ),
    );
  }
}

String _cartBonusPercentLabel() {
  final p = CartController.bonusCheckoutMaxPercent;
  if (p % 1 == 0) return p.toInt().toString();
  return p.toStringAsFixed(1);
}

class CartLoyaltySection extends StatelessWidget {
  const CartLoyaltySection({
    super.key,
    required this.promoController,
    required this.useBonuses,
    required this.availableBonuses,
    required this.bonusDeduction,
    required this.onPromoChanged,
    required this.onUseBonusesChanged,
    this.promoStatusText,
  });

  final TextEditingController promoController;
  final bool useBonuses;
  final int availableBonuses;
  final int bonusDeduction;
  final ValueChanged<String> onPromoChanged;
  final ValueChanged<bool> onUseBonusesChanged;
  final String? promoStatusText;

  @override
  Widget build(BuildContext context) {
    final lang = context.langCode;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            cartTr(CartStringKeys.loyalty, lang),
            style: AppTypography.heading(fontSize: 18),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: promoController,
            onChanged: onPromoChanged,
            decoration: InputDecoration(
              hintText: cartTr(CartStringKeys.promoHint, lang),
              filled: true,
              fillColor: AppColors.background,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 14,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.accent, width: 1.5),
              ),
            ),
          ),
          if (promoStatusText != null && promoStatusText!.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              promoStatusText!,
              style: AppTypography.caption(
                color: AppColors.textSecondary,
              ).copyWith(fontSize: 13, height: 1.35),
            ),
          ],
          const SizedBox(height: 12),
          Text(
            context.l10n.cartBonusLimitHint(_cartBonusPercentLabel()),
            style: AppTypography.productMeta().copyWith(
              fontSize: 12,
              height: 1.35,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      cartTr(CartStringKeys.spendBonuses, lang),
                      style: AppTypography.caption(fontWeight: FontWeight.w600)
                          .copyWith(fontSize: 14),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      cartTrFormat(
                        CartStringKeys.availableBonuses,
                        lang,
                        {'amount': formatWon(availableBonuses)},
                      ),
                      style: AppTypography.productMeta(),
                    ),
                  ],
                ),
              ),
              Switch(
                value: useBonuses,
                onChanged: onUseBonusesChanged,
                activeThumbColor: AppColors.accent,
                activeTrackColor: AppColors.accent.withValues(alpha: 0.35),
              ),
            ],
          ),
          if (useBonuses)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                '${context.l10n.cartBonusDiscountLabel}: - ${formatWon(bonusDeduction)}',
                style: AppTypography.price(
                  fontSize: 18,
                  color: AppColors.accent,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Итоговый расчёт корзины.
class CartSummarySection extends StatelessWidget {
  const CartSummarySection({
    super.key,
    required this.subtotal,
    required this.discount,
    required this.promoDiscount,
    required this.bonusDeduction,
    required this.total,
    this.sellerDiscount = 0,
    this.cashbackKrw = 0,
  });

  final int subtotal;
  final int discount;
  final int promoDiscount;
  final int bonusDeduction;
  final int total;
  final int sellerDiscount;
  final int cashbackKrw;

  @override
  Widget build(BuildContext context) {
    final lang = context.langCode;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          _SummaryRow(
            label: cartTr(CartStringKeys.subtotal, lang),
            amount: subtotal,
          ),
          const SizedBox(height: 8),
          _SummaryRow(
            label: cartTr(CartStringKeys.discount, lang),
            amount: -discount,
            valueColor: AppColors.saleRed,
          ),
          if (promoDiscount > 0) ...[
            const SizedBox(height: 8),
            _SummaryRow(
              label: cartTr(CartStringKeys.promoCode, lang),
              amount: -promoDiscount,
              valueColor: AppColors.accent,
            ),
          ],
          if (sellerDiscount > 0) ...[
            const SizedBox(height: 8),
            _SummaryRow(
              label: cartTr(CartStringKeys.promoCode, lang),
              amount: -sellerDiscount,
              valueColor: AppColors.accent,
            ),
          ],
          if (bonusDeduction > 0) ...[
            const SizedBox(height: 8),
            _SummaryRow(
              label: cartTr(CartStringKeys.bonusesSpent, lang),
              amount: -bonusDeduction,
              valueColor: AppColors.accent,
            ),
          ],
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Divider(color: AppColors.border, height: 1),
          ),
          _SummaryRow(
            label: cartTr(CartStringKeys.totalToPay, lang),
            amount: total,
            isTotal: true,
          ),
          const SizedBox(height: 8),
          _SummaryRow(
            label: cartTr(CartStringKeys.cashbackEarn, lang),
            amount: cashbackKrw,
            valueColor: AppColors.accent,
            showPlus: true,
          ),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.amount,
    this.valueColor,
    this.isTotal = false,
    this.showPlus = false,
  });

  final String label;
  final int amount;
  final Color? valueColor;
  final bool isTotal;
  final bool showPlus;

  @override
  Widget build(BuildContext context) {
    final valueStyle = isTotal
        ? AppTypography.price(fontSize: 18, color: AppColors.primary)
        : AppTypography.price(
            fontSize: 14,
            color: valueColor ?? AppColors.textPrimary,
          );
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: isTotal
              ? AppTypography.heading(fontSize: 16)
              : AppTypography.productMeta().copyWith(fontSize: 14),
        ),
        KrwText(
          amount: amount,
          showPlusSign: showPlus,
          style: valueStyle,
          digitStyle: valueStyle,
        ),
      ],
    );
  }
}

/// Нижняя панель оплаты корзины.
class CartCheckoutBar extends StatelessWidget {
  const CartCheckoutBar({
    super.key,
    required this.total,
    required this.onCheckout,
    this.checkoutEnabled = true,
  });

  final int total;
  final VoidCallback? onCheckout;
  final bool checkoutEnabled;

  @override
  Widget build(BuildContext context) {
    final lang = context.langCode;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: const BoxDecoration(
        color: AppColors.background,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: checkoutEnabled ? onCheckout : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.textOnPrimary,
                  disabledBackgroundColor:
                      AppColors.primary.withValues(alpha: 0.35),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  textStyle: AppTypography.caption(
                    color: AppColors.textOnPrimary,
                    fontWeight: FontWeight.w700,
                  ).copyWith(fontSize: 16),
                ),
                child: Text(cartTr(CartStringKeys.proceedCheckout, lang)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
