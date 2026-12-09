import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../shared/models/product_item.dart';
import '../../../../shared/widgets/product_image.dart';

/// Галерея изображений товара с индикатором страниц и кнопкой «Лайк».
class ProductGallery extends StatefulWidget {
  const ProductGallery({
    super.key,
    required this.product,
    this.isFavorite = false,
    this.onFavoriteToggle,
    this.showFavoriteButton = true,
  });

  final ProductItem product;
  final bool isFavorite;
  final VoidCallback? onFavoriteToggle;
  final bool showFavoriteButton;

  static const _placeholderIcons = [
    Icons.diamond_outlined,
    Icons.blur_circular_outlined,
    Icons.link_rounded,
    Icons.watch_outlined,
    Icons.favorite_border_rounded,
    Icons.circle_outlined,
    Icons.watch_rounded,
  ];

  @override
  State<ProductGallery> createState() => _ProductGalleryState();
}

class _ProductGalleryState extends State<ProductGallery> {
  final PageController _pageController = PageController();
  int _currentPage = 0;
  List<String> _photoUrls = const [];

  static const int _galleryMemCacheSize = 1080;

  @override
  void initState() {
    super.initState();
    _photoUrls = _galleryPhotoUrls(widget.product);
  }

  @override
  void didUpdateWidget(ProductGallery oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.product.id != widget.product.id ||
        !_samePhotoUrls(oldWidget.product, widget.product)) {
      _photoUrls = _galleryPhotoUrls(widget.product);
      if (oldWidget.product.id != widget.product.id) {
        _currentPage = 0;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || !_pageController.hasClients) return;
          _pageController.jumpToPage(0);
        });
      }
      _precacheAroundIndex(_currentPage);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _precacheAroundIndex(_currentPage);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  bool _samePhotoUrls(ProductItem a, ProductItem b) {
    final left = _galleryPhotoUrls(a);
    final right = _galleryPhotoUrls(b);
    if (left.length != right.length) return false;
    for (var i = 0; i < left.length; i++) {
      if (left[i] != right[i]) return false;
    }
    return true;
  }

  List<String> _galleryPhotoUrls(ProductItem product) {
    return product.images
        .map((url) => url.trim())
        .where((url) => url.isNotEmpty)
        .take(ProductItem.maxGalleryImages)
        .toList();
  }

  void _precacheAroundIndex(int index) {
    if (_photoUrls.isEmpty || !context.mounted) return;
    for (final i in <int>[index - 1, index, index + 1]) {
      if (i < 0 || i >= _photoUrls.length) continue;
      final url = _photoUrls[i];
      precacheImage(
        CachedNetworkImageProvider(url, cacheKey: url),
        context,
      ).catchError((_) {});
    }
  }

  void _onPageChanged(int index) {
    setState(() => _currentPage = index);
    _precacheAroundIndex(index);
  }

  @override
  Widget build(BuildContext context) {
    final hasPhotos = _photoUrls.isNotEmpty;
    const placeholderPageCount = ProductItem.maxGalleryImages;
    final pageCount = hasPhotos ? _photoUrls.length : placeholderPageCount;

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 600;
        final galleryHeight = wide ? 500.0 : 360.0;
        final imageFit = wide ? BoxFit.contain : BoxFit.cover;

        return SizedBox(
          height: galleryHeight,
          child: Stack(
            children: [
              ScrollConfiguration(
                behavior: const _GalleryScrollBehavior(),
                child: PageView.builder(
                  controller: _pageController,
                  allowImplicitScrolling: true,
                  itemCount: pageCount,
                  onPageChanged: _onPageChanged,
                  itemBuilder: (context, index) {
                    return Container(
                      margin: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(
                        color: AppColors.cardBackground,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.border),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: hasPhotos
                          ? ProductImage(
                              product: widget.product,
                              imageUrlOverride: _photoUrls[index],
                              fit: imageFit,
                              placeholderIconSize: 120,
                              memCacheWidth: _galleryMemCacheSize,
                              memCacheHeight: _galleryMemCacheSize,
                              showLoadingSpinner: false,
                            )
                          : Center(
                              child: Icon(
                                ProductGallery._placeholderIcons[widget
                                            .product.iconIndex %
                                        ProductGallery
                                            ._placeholderIcons.length],
                                size: 120,
                                color: AppColors.accent.withValues(alpha: 0.45),
                              ),
                            ),
                    );
                  },
                ),
              ),
              if (widget.showFavoriteButton && widget.onFavoriteToggle != null)
                Positioned(
                  top: 16,
                  right: 28,
                  child: _GalleryFavoriteButton(
                    isFavorite: widget.isFavorite,
                    onTap: widget.onFavoriteToggle!,
                  ),
                ),
              if (pageCount > 1) ...[
                if (_currentPage > 0)
                  Positioned(
                    left: 24,
                    top: 0,
                    bottom: 0,
                    child: Center(
                      child: _GalleryNavButton(
                        icon: Icons.chevron_left,
                        onPressed: () {
                          if (!_pageController.hasClients) return;
                          _pageController.previousPage(
                            duration: const Duration(milliseconds: 280),
                            curve: Curves.easeOut,
                          );
                        },
                      ),
                    ),
                  ),
                if (_currentPage < pageCount - 1)
                  Positioned(
                    right: 24,
                    top: 0,
                    bottom: 0,
                    child: Center(
                      child: _GalleryNavButton(
                        icon: Icons.chevron_right,
                        onPressed: () {
                          if (!_pageController.hasClients) return;
                          _pageController.nextPage(
                            duration: const Duration(milliseconds: 280),
                            curve: Curves.easeOut,
                          );
                        },
                      ),
                    ),
                  ),
                Positioned(
                  bottom: 16,
                  left: 0,
                  right: 0,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(pageCount, (index) {
                      final isActive = index == _currentPage;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        width: isActive ? 20 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: isActive
                              ? AppColors.accent
                              : AppColors.textSecondary.withValues(alpha: 0.35),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      );
                    }),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// Перелистывание галереи мышью / трекпадом на Desktop Web.
class _GalleryScrollBehavior extends MaterialScrollBehavior {
  const _GalleryScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
      };
}

class _GalleryNavButton extends StatelessWidget {
  const _GalleryNavButton({
    required this.icon,
    required this.onPressed,
  });

  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.background.withValues(alpha: 0.72),
      shape: const CircleBorder(),
      elevation: 1,
      shadowColor: AppColors.primary.withValues(alpha: 0.15),
      child: InkWell(
        onTap: onPressed,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 40,
          height: 40,
          child: Icon(icon, color: AppColors.textPrimary, size: 28),
        ),
      ),
    );
  }
}

class _GalleryFavoriteButton extends StatelessWidget {
  const _GalleryFavoriteButton({
    required this.isFavorite,
    required this.onTap,
  });

  final bool isFavorite;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.background.withValues(alpha: 0.94),
      shape: const CircleBorder(),
      elevation: 2,
      shadowColor: AppColors.primary.withValues(alpha: 0.12),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 44,
          height: 44,
          child: Icon(
            isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
            color: isFavorite ? AppColors.saleRed : AppColors.textPrimary,
          ),
        ),
      ),
    );
  }
}