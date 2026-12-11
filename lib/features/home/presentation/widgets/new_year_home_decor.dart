import 'package:flutter/material.dart';

import '../../../../core/theme/seasonal_palette.dart';

/// Полупрозрачные снежинки в шапке главной (не перехватывают касания).
class NewYearHomeSnowOverlay extends StatelessWidget {
  const NewYearHomeSnowOverlay({super.key});

  static const _flakes = [
    (left: 0.06, top: 12.0, size: 14.0, opacity: 0.22),
    (left: 0.22, top: 28.0, size: 11.0, opacity: 0.18),
    (left: 0.38, top: 8.0, size: 16.0, opacity: 0.2),
    (left: 0.55, top: 22.0, size: 12.0, opacity: 0.16),
    (left: 0.72, top: 6.0, size: 15.0, opacity: 0.21),
    (left: 0.88, top: 18.0, size: 13.0, opacity: 0.17),
  ];

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;

    return IgnorePointer(
      child: SizedBox(
        height: 88,
        width: width,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            for (final f in _flakes)
              Positioned(
                left: width * f.left,
                top: f.top,
                child: Icon(
                  Icons.ac_unit,
                  size: f.size,
                  color: SeasonalPalette.headingSapphire
                      .withValues(alpha: f.opacity),
                ),
              ),
          ],
        ),
      ),
    );
  }
}