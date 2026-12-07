import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../models/product_item.dart';

/// Фото товара из Supabase Storage или декоративная заглушка.
class ProductImage extends StatelessWidget {
  const ProductImage({
    super.key,
    required this.product,
    this.imageUrlOverride,
    this.fit = BoxFit.cover,
    this.placeholderIconSize = 48,
    this.placeholderAlignment = Alignment.center,
    /// Декодировать превью примерно в этом размере (снижает давление на GPU/WebGL в сетках).
    this.memCacheWidth,
    this.memCacheHeight,
    this.showLoadingSpinner = true,
  });

  final ProductItem product;
  /// URL кадра галереи; если null — [ProductItem.imageUrl].
  final String? imageUrlOverride;
  final BoxFit fit;
  final double placeholderIconSize;
  final Alignment placeholderAlignment;
  final int? memCacheWidth;
  final int? memCacheHeight;
  final bool showLoadingSpinner;

  static const Color imageBackground = Color(0xFFF8F8F8);

  static const _placeholderIcons = [
    Icons.diamond_outlined,
    Icons.blur_circular_outlined,
    Icons.link_rounded,
    Icons.watch_outlined,
    Icons.favorite_border_rounded,
    Icons.circle_outlined,
    Icons.watch_rounded,
  ];

  String? get _url {
    final raw = (imageUrlOverride ?? product.imageUrl)?.trim();
    if (raw == null || raw.isEmpty) return null;
    return raw;
  }

  Widget _placeholder() {
    final icon =
        _placeholderIcons[product.iconIndex % _placeholderIcons.length];
    return ColoredBox(
      color: imageBackground,
      child: Align(
        alignment: placeholderAlignment,
        child: Icon(
          icon,
          size: placeholderIconSize,
          color: AppColors.accent.withValues(alpha: 0.55),
        ),
      ),
    );
  }

  Widget _loadingPlaceholder() {
    return ColoredBox(
      color: imageBackground,
      child: showLoadingSpinner
          ? Center(
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.accent.withValues(alpha: 0.85),
                ),
              ),
            )
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final url = _url;
    if (url == null) {
      return _placeholder();
    }

    if (kIsWeb) {
      return ColoredBox(
        color: imageBackground,
        child: Image.network(
          url,
          fit: fit,
          width: double.infinity,
          height: double.infinity,
          gaplessPlayback: true,
          filterQuality: FilterQuality.medium,
          loadingBuilder: (context, child, loadingProgress) {
            if (loadingProgress == null) return child;
            return _loadingPlaceholder();
          },
          errorBuilder: (context, error, stackTrace) => _placeholder(),
        ),
      );
    }

    final cacheWidth = memCacheWidth;
    final cacheHeight = memCacheHeight ?? cacheWidth;

    return ColoredBox(
      color: imageBackground,
      child: CachedNetworkImage(
        imageUrl: url,
        cacheKey: url,
        fit: fit,
        width: double.infinity,
        height: double.infinity,
        memCacheWidth: cacheWidth,
        memCacheHeight: cacheHeight,
        fadeInDuration: Duration.zero,
        fadeOutDuration: Duration.zero,
        placeholder: (context, _) => _loadingPlaceholder(),
        errorWidget: (context, url, error) => _placeholder(),
        imageBuilder: (context, imageProvider) => Image(
          image: imageProvider,
          fit: fit,
          width: double.infinity,
          height: double.infinity,
          gaplessPlayback: true,
          filterQuality: FilterQuality.medium,
          matchTextDirection: true,
        ),
      ),
    );
  }
}