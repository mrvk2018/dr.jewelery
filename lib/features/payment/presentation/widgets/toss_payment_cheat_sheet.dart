import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/l10n/payment_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';

/// Toss Payments: интерактивная шпаргалка с подсветкой корейских кнопок.
class TossPaymentCheatSheet extends StatefulWidget {
  const TossPaymentCheatSheet({
    super.key,
    this.compact = false,
  });

  final bool compact;

  @override
  State<TossPaymentCheatSheet> createState() => _TossPaymentCheatSheetState();

  static Future<void> showModal(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) {
        final height = MediaQuery.sizeOf(sheetContext).height * 0.88;
        return SizedBox(
          height: height,
          child: Column(
            children: [
              const SizedBox(height: 8),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  child: TossPaymentCheatSheet(compact: true),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _TossPaymentCheatSheetState extends State<TossPaymentCheatSheet> {
  int _selectedTab = 0;

  String _tr(String key) => paymentTr(key, context.langCode);

  static const _tabMeta = <({String titleKey, String koKey})>[
    (
      titleKey: PaymentStringKeys.tossCheatTab1Title,
      koKey: PaymentStringKeys.tossCheatTab1Ko,
    ),
    (
      titleKey: PaymentStringKeys.tossCheatTab2Title,
      koKey: PaymentStringKeys.tossCheatTab2Ko,
    ),
    (
      titleKey: PaymentStringKeys.tossCheatTab3Title,
      koKey: PaymentStringKeys.tossCheatTab3Ko,
    ),
    (
      titleKey: PaymentStringKeys.tossCheatTab4Title,
      koKey: PaymentStringKeys.tossCheatTab4Ko,
    ),
  ];

  static const _stepKeysByTab = <List<String>>[
    [
      PaymentStringKeys.tossCheatBankStep1,
      PaymentStringKeys.tossCheatBankStep2,
      PaymentStringKeys.tossCheatBankStep3,
      PaymentStringKeys.tossCheatBankStep4,
      PaymentStringKeys.tossCheatBankStep5,
    ],
    [
      PaymentStringKeys.tossCheatKakaoStep1,
      PaymentStringKeys.tossCheatKakaoStep2,
      PaymentStringKeys.tossCheatKakaoStep3,
    ],
    [
      PaymentStringKeys.tossCheatTossStep1,
      PaymentStringKeys.tossCheatTossStep2,
      PaymentStringKeys.tossCheatTossStep3,
    ],
    [
      PaymentStringKeys.tossCheatTransferLine,
      PaymentStringKeys.tossCheatForeignCardLine,
    ],
  ];

  Future<void> _copyCheatSheet() async {
    final lang = context.langCode;
    final buffer = StringBuffer()
      ..writeln(paymentTr(PaymentStringKeys.tossCheatSheetTitle, lang))
      ..writeln()
      ..writeln(paymentTr(PaymentStringKeys.tossCheatSheetSubtitle, lang))
      ..writeln();

    for (var t = 0; t < _tabMeta.length; t++) {
      final meta = _tabMeta[t];
      buffer.writeln(
        '${paymentTr(meta.titleKey, lang)} (${paymentTr(meta.koKey, lang)})',
      );
      for (final key in _stepKeysByTab[t]) {
        buffer.writeln('• ${paymentTr(key, lang)}');
      }
      buffer.writeln();
    }
    buffer.writeln(paymentTr(PaymentStringKeys.tossCheatSafariNote, lang));

    await Clipboard.setData(ClipboardData(text: buffer.toString()));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(_tr(PaymentStringKeys.tossCheatCopiedSnack)),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final compact = widget.compact;
    final titleSize = compact ? 17.0 : 18.0;
    final steps = _stepKeysByTab[_selectedTab];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          _tr(PaymentStringKeys.tossCheatSheetTitle),
          style: AppTypography.heading(fontSize: titleSize),
        ),
        if (!compact) const SizedBox(height: 8),
        Text(
          _tr(PaymentStringKeys.tossCheatSheetSubtitle),
          style: AppTypography.productMeta().copyWith(
            fontSize: compact ? 12 : 13,
            height: 1.45,
            color: AppColors.textSecondary,
          ),
        ),
        SizedBox(height: compact ? 12 : 16),
        _PaymentMethodTabs(
          selectedIndex: _selectedTab,
          tabMeta: _tabMeta,
          langCode: context.langCode,
          compact: compact,
          onSelected: (index) => setState(() => _selectedTab = index),
        ),
        SizedBox(height: compact ? 12 : 16),
        ...steps.map(
          (key) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _HighlightedInstructionLine(
              text: _tr(key),
              compact: compact,
            ),
          ),
        ),
        _HighlightedInstructionLine(
          text: _tr(PaymentStringKeys.tossCheatSafariNote),
          compact: compact,
          emphasized: true,
        ),
        SizedBox(height: compact ? 12 : 16),
        OutlinedButton.icon(
          onPressed: _copyCheatSheet,
          icon: const Icon(Icons.copy_rounded, size: 18),
          label: Text(_tr(PaymentStringKeys.tossCheatCopyButton)),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.primary,
            side: const BorderSide(color: AppColors.border),
            padding: EdgeInsets.symmetric(vertical: compact ? 10 : 12),
          ),
        ),
      ],
    );
  }
}

class _PaymentMethodTabs extends StatelessWidget {
  const _PaymentMethodTabs({
    required this.selectedIndex,
    required this.tabMeta,
    required this.langCode,
    required this.compact,
    required this.onSelected,
  });

  final int selectedIndex;
  final List<({String titleKey, String koKey})> tabMeta;
  final String langCode;
  final bool compact;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: List.generate(tabMeta.length, (index) {
        final meta = tabMeta[index];
        final selected = index == selectedIndex;
        return Material(
          color: selected
              ? AppColors.primary.withValues(alpha: 0.12)
              : AppColors.cardBackground,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            onTap: () => onSelected(index),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              width: compact ? double.infinity : null,
              constraints: compact
                  ? null
                  : const BoxConstraints(minWidth: 140, maxWidth: 200),
              padding: EdgeInsets.symmetric(
                horizontal: 12,
                vertical: compact ? 10 : 12,
              ),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: selected ? AppColors.primary : AppColors.border,
                  width: selected ? 1.5 : 1,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    paymentTr(meta.titleKey, langCode),
                    style: AppTypography.caption(
                      fontWeight: FontWeight.w700,
                      color: selected ? AppColors.primary : AppColors.textPrimary,
                    ).copyWith(fontSize: compact ? 12 : 13),
                  ),
                  const SizedBox(height: 4),
                  TossKoBadge(label: paymentTr(meta.koKey, langCode)),
                ],
              ),
            ),
          ),
        );
      }),
    );
  }
}

class _HighlightedInstructionLine extends StatelessWidget {
  const _HighlightedInstructionLine({
    required this.text,
    required this.compact,
    this.emphasized = false,
  });

  final String text;
  final bool compact;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(compact ? 10 : 12),
      decoration: BoxDecoration(
        color: emphasized
            ? AppColors.accent.withValues(alpha: 0.08)
            : AppColors.cardBackground,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: emphasized
              ? AppColors.accent.withValues(alpha: 0.35)
              : AppColors.border.withValues(alpha: 0.8),
        ),
      ),
      child: TossBracketHighlightedText(
        text: text,
        baseStyle: AppTypography.productMeta().copyWith(
          fontSize: compact ? 12.5 : 13.5,
          height: 1.5,
        ),
      ),
    );
  }
}

/// Парсит `[корейский текст]` и рисует цветные бейджи.
class TossBracketHighlightedText extends StatelessWidget {
  const TossBracketHighlightedText({
    super.key,
    required this.text,
    required this.baseStyle,
  });

  final String text;
  final TextStyle baseStyle;

  static final RegExp _bracketPattern = RegExp(r'\[([^\]]+)\]');

  @override
  Widget build(BuildContext context) {
    final spans = <InlineSpan>[];
    var lastEnd = 0;

    for (final match in _bracketPattern.allMatches(text)) {
      if (match.start > lastEnd) {
        spans.add(TextSpan(text: text.substring(lastEnd, match.start)));
      }
      final label = match.group(1) ?? '';
      spans.add(
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
            child: TossKoBadge(label: label),
          ),
        ),
      );
      lastEnd = match.end;
    }
    if (lastEnd < text.length) {
      spans.add(TextSpan(text: text.substring(lastEnd)));
    }

    return Text.rich(
      TextSpan(style: baseStyle, children: spans),
    );
  }
}

class TossKoBadge extends StatelessWidget {
  const TossKoBadge({super.key, required this.label});

  final String label;

  static const _tossBlue = Color(0xFF3182F6);
  static const _kakaoYellow = Color(0xFFFEE500);
  static const _naverGreen = Color(0xFF03C75A);

  (Color bg, Color fg) _colorsFor(String value) {
    if (value.contains('카카오')) {
      return (_kakaoYellow, const Color(0xFF191600));
    }
    if (value.contains('네이버')) {
      return (_naverGreen, Colors.white);
    }
    return (_tossBlue, Colors.white);
  }

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = _colorsFor(label);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: fg,
          fontWeight: FontWeight.w700,
          fontSize: 12,
          height: 1.1,
        ),
      ),
    );
  }
}

/// Верхняя панель в окне Toss: открыть шпаргалку в bottom sheet.
class TossPaymentCheatSheetTopBar extends StatelessWidget {
  const TossPaymentCheatSheetTopBar({super.key});

  @override
  Widget build(BuildContext context) {
    final label = paymentTr(
      PaymentStringKeys.tossCheatOpenButton,
      context.langCode,
    );
    return Material(
      color: AppColors.primary.withValues(alpha: 0.9),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: TextButton.icon(
          onPressed: () => TossPaymentCheatSheet.showModal(context),
          icon: const Icon(
            Icons.menu_book_outlined,
            color: AppColors.accent,
            size: 20,
          ),
          label: Text(
            label,
            style: AppTypography.caption(
              color: AppColors.accent,
              fontWeight: FontWeight.w700,
            ).copyWith(fontSize: 13),
          ),
        ),
      ),
    );
  }
}

/// Плашка со стрелкой над кнопкой «Оплатить» в окне Toss.
class TossPaymentPayArrowHint extends StatefulWidget {
  const TossPaymentPayArrowHint({super.key, required this.visible});

  final bool visible;

  @override
  State<TossPaymentPayArrowHint> createState() => _TossPaymentPayArrowHintState();
}

class _TossPaymentPayArrowHintState extends State<TossPaymentPayArrowHint>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _bounce;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    )..repeat(reverse: true);
    _bounce = Tween<double>(begin: 0, end: 6).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.visible) return const SizedBox.shrink();

    final hint = paymentTr(
      PaymentStringKeys.tossCheatArrowHint,
      context.langCode,
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
      child: Material(
        elevation: 2,
        borderRadius: BorderRadius.circular(10),
        color: AppColors.accent.withValues(alpha: 0.95),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TossBracketHighlightedText(
                  text: hint,
                  baseStyle: AppTypography.caption(
                    color: AppColors.textOnAccent,
                    fontWeight: FontWeight.w600,
                  ).copyWith(fontSize: 12, height: 1.35),
                ),
              ),
              const SizedBox(width: 6),
              AnimatedBuilder(
                animation: _bounce,
                builder: (context, child) {
                  return Transform.translate(
                    offset: Offset(0, _bounce.value),
                    child: child,
                  );
                },
                child: Text(
                  '↓',
                  style: AppTypography.heading(
                    fontSize: 20,
                    color: AppColors.textOnAccent,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}