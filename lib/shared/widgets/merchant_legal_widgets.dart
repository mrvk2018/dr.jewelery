import 'package:flutter/material.dart';

import '../../core/constants/merchant_legal_info.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';

/// Компактный футер 사업자 정보 (Toss 심사).
class MerchantLegalCompactFooter extends StatelessWidget {
  const MerchantLegalCompactFooter({super.key});

  @override
  Widget build(BuildContext context) {
    final lines = MerchantLegalInfo.compactFooterLinesKo();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            MerchantLegalInfo.businessInfoExpansionTitleKo,
            style: AppTypography.caption(fontWeight: FontWeight.w700)
                .copyWith(fontSize: 12, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 8),
          for (final line in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                line,
                style: AppTypography.productMeta().copyWith(
                  fontSize: 10,
                  color: AppColors.textSecondary,
                  height: 1.45,
                ),
              ),
            ),
          const SizedBox(height: 8),
          const MerchantLegalPolicyButtons(),
        ],
      ),
    );
  }
}

/// Кнопки открытия полных текстов 약관 / 개인정보 / 배송·반품.
class MerchantLegalPolicyButtons extends StatelessWidget {
  const MerchantLegalPolicyButtons({super.key, this.dense = false});

  final bool dense;

  @override
  Widget build(BuildContext context) {
    final style = TextButton.styleFrom(
      padding: dense
          ? const EdgeInsets.symmetric(horizontal: 8, vertical: 4)
          : const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      minimumSize: Size.zero,
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      foregroundColor: AppColors.accent,
    );

    return Wrap(
      spacing: 4,
      runSpacing: 0,
      children: [
        TextButton(
          style: style,
          onPressed: () => showMerchantLegalDocumentSheet(
            context,
            title: MerchantLegalInfo.termsTitleKo,
            bodyKo: MerchantLegalInfo.termsBodyKo,
            bodyRu: MerchantLegalInfo.termsBodyRu,
            bodyEn: MerchantLegalInfo.termsBodyEn,
          ),
          child: Text(
            MerchantLegalInfo.termsTitleKo,
            style: AppTypography.caption().copyWith(fontSize: dense ? 11 : 12),
          ),
        ),
        TextButton(
          style: style,
          onPressed: () => showMerchantLegalDocumentSheet(
            context,
            title: MerchantLegalInfo.privacyTitleKo,
            bodyKo: MerchantLegalInfo.privacyBodyKo,
            bodyRu: MerchantLegalInfo.privacyBodyRu,
            bodyEn: MerchantLegalInfo.privacyBodyEn,
          ),
          child: Text(
            MerchantLegalInfo.privacyTitleKo,
            style: AppTypography.caption().copyWith(fontSize: dense ? 11 : 12),
          ),
        ),
        TextButton(
          style: style,
          onPressed: () => showMerchantLegalDocumentSheet(
            context,
            title: MerchantLegalInfo.shippingReturnTitleKo,
            bodyKo: MerchantLegalInfo.shippingReturnBodyKo,
            bodyRu: MerchantLegalInfo.shippingReturnBodyRu,
            bodyEn: MerchantLegalInfo.shippingReturnBodyEn,
          ),
          child: Text(
            MerchantLegalInfo.shippingReturnTitleKo,
            style: AppTypography.caption().copyWith(fontSize: dense ? 11 : 12),
          ),
        ),
      ],
    );
  }
}

Future<void> showMerchantLegalDocumentSheet(
  BuildContext context, {
  required String title,
  required String bodyKo,
  required String bodyRu,
  required String bodyEn,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.background,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (sheetContext) {
      return DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.75,
        minChildSize: 0.4,
        maxChildSize: 0.95,
        builder: (context, scrollController) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(title, style: AppTypography.heading(fontSize: 18)),
                const SizedBox(height: 12),
                Expanded(
                  child: Scrollbar(
                    controller: scrollController,
                    thumbVisibility: true,
                    child: SingleChildScrollView(
                      controller: scrollController,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _LegalDocSection(label: '한국어', body: bodyKo),
                          const SizedBox(height: 16),
                          _LegalDocSection(label: 'Русский', body: bodyRu),
                          const SizedBox(height: 16),
                          _LegalDocSection(label: 'English', body: bodyEn),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 48,
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(sheetContext).pop(),
                    child: const Text('닫기'),
                  ),
                ),
              ],
            ),
          );
        },
      );
    },
  );
}

class _LegalDocSection extends StatelessWidget {
  const _LegalDocSection({required this.label, required this.body});

  final String label;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTypography.caption(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        Text(
          body,
          style: AppTypography.productMeta().copyWith(
            fontSize: 13,
            height: 1.5,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}

/// Блок перед оплатой: 사업자 정보 + политики + optional refund expansion.
class MerchantLegalPaymentDisclosure extends StatelessWidget {
  const MerchantLegalPaymentDisclosure({super.key, required this.maxHeight});

  final double maxHeight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bodyStyle = theme.textTheme.bodySmall?.copyWith(
          color: AppColors.textSecondary,
          height: 1.45,
        ) ??
        AppTypography.productMeta().copyWith(fontSize: 12, height: 1.45);
    final titleStyle = theme.textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w600,
        ) ??
        AppTypography.caption(fontWeight: FontWeight.w700).copyWith(fontSize: 14);

    return Material(
      color: AppColors.cardBackground,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ExpansionTile(
                initiallyExpanded: true,
                tilePadding: const EdgeInsets.symmetric(horizontal: 12),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                title: Text(
                  MerchantLegalInfo.businessInfoExpansionTitleKo,
                  style: titleStyle,
                ),
                children: [
                  Text(
                    MerchantLegalInfo.businessInfoBodyKo,
                    style: bodyStyle,
                  ),
                ],
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 12),
                child: MerchantLegalPolicyButtons(dense: true),
              ),
              const Divider(height: 1, color: AppColors.border),
              ExpansionTile(
                tilePadding: const EdgeInsets.symmetric(horizontal: 12),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                title: Text(
                  MerchantLegalInfo.shippingReturnTitleKo,
                  style: titleStyle,
                ),
                children: [
                  Text(
                    MerchantLegalInfo.shippingReturnBodyKo,
                    style: bodyStyle,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}