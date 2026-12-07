import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/store_location_utils.dart';

/// Диалог выбора магазина смены (только продавец).
Future<String?> showSellerShiftStoreDialog(
  BuildContext context, {
  String? suggestedStoreCode,
}) {
  return showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => _SellerShiftStoreDialog(
      suggestedStoreCode: suggestedStoreCode,
    ),
  );
}

class _SellerShiftStoreDialog extends StatefulWidget {
  const _SellerShiftStoreDialog({this.suggestedStoreCode});

  final String? suggestedStoreCode;

  @override
  State<_SellerShiftStoreDialog> createState() =>
      _SellerShiftStoreDialogState();
}

class _SellerShiftStoreDialogState extends State<_SellerShiftStoreDialog> {
  late String _picked;

  @override
  void initState() {
    super.initState();
    final suggested = widget.suggestedStoreCode?.trim().toUpperCase();
    _picked = suggested == StoreLocationCode.ans
        ? StoreLocationCode.ans
        : StoreLocationCode.icn;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        'В каком магазине вы сегодня работаете?',
        style: AppTypography.heading(fontSize: 18),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Сканер POS и оформление продажи привязаны к выбранной точке.',
            style: AppTypography.productMeta(),
          ),
          const SizedBox(height: 16),
          _StoreChoiceButton(
            label: 'Инчхон (ICN)',
            selected: _picked == StoreLocationCode.icn,
            onTap: () => setState(() => _picked = StoreLocationCode.icn),
          ),
          const SizedBox(height: 10),
          _StoreChoiceButton(
            label: 'Ансан (ANS)',
            selected: _picked == StoreLocationCode.ans,
            onTap: () => setState(() => _picked = StoreLocationCode.ans),
          ),
        ],
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(context, _picked),
          child: const Text('Подтвердить'),
        ),
      ],
    );
  }
}

class SellerShiftStoreBadge extends StatelessWidget {
  const SellerShiftStoreBadge({
    super.key,
    required this.storeCode,
    required this.onTap,
    this.labelPrefix,
  });

  final String storeCode;
  final VoidCallback onTap;
  final String? labelPrefix;

  @override
  Widget build(BuildContext context) {
    final branch = storeLocationDisplayLabel(storeCode);
    final label = labelPrefix != null && labelPrefix!.isNotEmpty
        ? '$labelPrefix: $branch'
        : branch;
    return Material(
      color: AppColors.cardBackground,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.storefront_outlined,
                size: 16,
                color: AppColors.primary,
              ),
              const SizedBox(width: 4),
              Text(
                label,
                style: AppTypography.productMeta().copyWith(
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
              const SizedBox(width: 2),
              Icon(
                Icons.expand_more,
                size: 16,
                color: AppColors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StoreChoiceButton extends StatelessWidget {
  const _StoreChoiceButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final border = selected ? AppColors.primary : AppColors.border;
    final fill = selected
        ? AppColors.primary.withValues(alpha: 0.12)
        : AppColors.cardBackground;
    return Material(
      color: fill,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: border, width: selected ? 2 : 1),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: AppTypography.heading(fontSize: 17).copyWith(
              color: selected ? AppColors.primary : AppColors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}