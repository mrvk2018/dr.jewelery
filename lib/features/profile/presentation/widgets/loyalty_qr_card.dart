import 'package:barcode/barcode.dart';
import 'package:flutter/material.dart';

import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/l10n/profile_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';

/// Карта лояльности с QR персонального кода DJ-XXXXXXXX.
class LoyaltyQrCard extends StatelessWidget {
  const LoyaltyQrCard({
    super.key,
    required this.cardNumber,
    required this.ownerName,
  });

  final String cardNumber;
  final String ownerName;

  @override
  Widget build(BuildContext context) {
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
            profileTr(ProfileStringKeys.loyaltyCard, context.langCode),
            style: AppTypography.heading(fontSize: 18),
          ),
          const SizedBox(height: 4),
          Text(
            ownerName,
            style: AppTypography.productMeta().copyWith(fontSize: 13),
          ),
          const SizedBox(height: 16),
          Center(
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: _LoyaltyQrImage(data: cardNumber, size: 160),
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: Text(
              cardNumber,
              style: AppTypography.caption(fontWeight: FontWeight.w600)
                  .copyWith(fontSize: 13, letterSpacing: 1.2),
            ),
          ),
        ],
      ),
    );
  }
}

class _LoyaltyQrImage extends StatelessWidget {
  const _LoyaltyQrImage({required this.data, required this.size});

  final String data;
  final double size;

  @override
  Widget build(BuildContext context) {
    final value = data.trim();
    if (value.isEmpty) return SizedBox(width: size, height: size);
    final bars = Barcode.qrCode()
        .make(value, width: size, height: size, drawText: false)
        .whereType<BarcodeBar>()
        .toList(growable: false);
    return CustomPaint(
      size: Size(size, size),
      painter: _QrBarsPainter(bars),
    );
  }
}

class _QrBarsPainter extends CustomPainter {
  const _QrBarsPainter(this.bars);

  final List<BarcodeBar> bars;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0xFF111111);
    for (final bar in bars) {
      if (!bar.black) continue;
      canvas.drawRect(
        Rect.fromLTWH(bar.left, bar.top, bar.width, bar.height),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _QrBarsPainter oldDelegate) =>
      oldDelegate.bars != bars;
}
