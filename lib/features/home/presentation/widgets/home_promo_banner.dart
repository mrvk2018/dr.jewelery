import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

/// Горизонтальная карусель графических промо-баннеров (assets).
class HomePromoBanner extends StatefulWidget {
  const HomePromoBanner({
    super.key,
    this.onOpenProfile,
    this.onOpenCatalog,
  });

  final VoidCallback? onOpenProfile;
  final VoidCallback? onOpenCatalog;

  static const _bannerAspectRatio = 3407 / 2005;

  static const _slides = <_PromoSlide>[
    _PromoSlide(
      assetPath: 'assets/images/promo_first_50.jpg',
      action: _PromoTapAction.profile,
    ),
    _PromoSlide(
      assetPath: 'assets/images/promo_invite_friend.jpg',
      action: _PromoTapAction.profile,
    ),
    _PromoSlide(
      assetPath: 'assets/images/promo_banner_3.jpg',
      action: _PromoTapAction.profile,
    ),
    _PromoSlide(
      assetPath: 'assets/images/promo_banner_4.jpg',
      action: _PromoTapAction.catalog,
    ),
    _PromoSlide(
      assetPath: 'assets/images/promo_banner_5.jpg',
      action: _PromoTapAction.profile,
    ),
  ];

  @override
  State<HomePromoBanner> createState() => _HomePromoBannerState();
}

enum _PromoTapAction { profile, catalog, none }

class _PromoSlide {
  const _PromoSlide({required this.assetPath, required this.action});

  final String assetPath;
  final _PromoTapAction action;
}

class _HomePromoBannerState extends State<HomePromoBanner> {
  final _pageController = PageController();
  int _pageIndex = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _goToPage(int index) {
    final count = HomePromoBanner._slides.length;
    if (index < 0 || index >= count) return;
    unawaited(
      _pageController.animateToPage(
        index,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  VoidCallback? _onTapForSlide(_PromoSlide slide) {
    return switch (slide.action) {
      _PromoTapAction.profile => widget.onOpenProfile,
      _PromoTapAction.catalog => widget.onOpenCatalog,
      _PromoTapAction.none => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final showArrows = width >= 720;
    final slides = HomePromoBanner._slides;
    final contentWidth = width - 32 - 8;
    final bannerHeight = contentWidth / HomePromoBanner._bannerAspectRatio;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Column(
        children: [
          SizedBox(
            height: bannerHeight,
            child: Stack(
              alignment: Alignment.center,
              children: [
                PageView.builder(
                  controller: _pageController,
                  physics: const BouncingScrollPhysics(
                    parent: AlwaysScrollableScrollPhysics(),
                  ),
                  scrollBehavior: ScrollConfiguration.of(context).copyWith(
                    dragDevices: {
                      PointerDeviceKind.touch,
                      PointerDeviceKind.mouse,
                      PointerDeviceKind.trackpad,
                    },
                  ),
                  itemCount: slides.length,
                  onPageChanged: (index) => setState(() => _pageIndex = index),
                  itemBuilder: (context, index) {
                    final slide = slides[index];
                    return _GraphicPromoSlide(
                      assetPath: slide.assetPath,
                      onTap: _onTapForSlide(slide),
                    );
                  },
                ),
                if (showArrows) ...[
                  Positioned(
                    left: 0,
                    child: _CarouselArrow(
                      icon: Icons.chevron_left_rounded,
                      onPressed:
                          _pageIndex > 0 ? () => _goToPage(_pageIndex - 1) : null,
                    ),
                  ),
                  Positioned(
                    right: 0,
                    child: _CarouselArrow(
                      icon: Icons.chevron_right_rounded,
                      onPressed: _pageIndex < slides.length - 1
                          ? () => _goToPage(_pageIndex + 1)
                          : null,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
          _PageDots(count: slides.length, index: _pageIndex),
        ],
      ),
    );
  }
}

class _GraphicPromoSlide extends StatelessWidget {
  const _GraphicPromoSlide({
    required this.assetPath,
    required this.onTap,
  });

  final String assetPath;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tappable = onTap != null;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: MouseRegion(
        cursor: tappable ? SystemMouseCursors.click : SystemMouseCursors.basic,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(16),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.12),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Image.asset(
                  assetPath,
                  fit: BoxFit.contain,
                  alignment: Alignment.center,
                  width: double.infinity,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CarouselArrow extends StatelessWidget {
  const _CarouselArrow({required this.icon, required this.onPressed});

  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return Material(
      color: Colors.black.withValues(alpha: 0.22),
      shape: const CircleBorder(),
      child: IconButton(
        onPressed: onPressed,
        icon: Icon(icon, color: Colors.white.withValues(alpha: enabled ? 1 : 0.35)),
      ),
    );
  }
}

class _PageDots extends StatelessWidget {
  const _PageDots({required this.count, required this.index});

  final int count;
  final int index;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < count; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            margin: const EdgeInsets.symmetric(horizontal: 4),
            width: i == index ? 18 : 7,
            height: 7,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              color: i == index
                  ? const Color(0xFFC9A227)
                  : Colors.black.withValues(alpha: 0.2),
            ),
          ),
      ],
    );
  }
}