import 'package:flutter/material.dart';

import '../../../checkout/presentation/pages/checkout_screen.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/utils/product_size_utils.dart';
import '../../../../shared/providers/cart_controller.dart';
import '../../../../core/l10n/app_locale_codes.dart';
import '../../../../core/l10n/localized_text.dart';
import '../../../../core/l10n/profile_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/jewelry_purchase_button.dart';
import '../../../../core/widgets/krw_text.dart';
import '../../../../shared/models/product_item.dart';
import '../../../../shared/providers/cart_scope.dart';
import '../../../../shared/providers/favorites_scope.dart';
import '../../../../shared/widgets/out_of_stock_plaque.dart';
import '../widgets/product_gallery.dart';
import '../../../support/presentation/widgets/customer_support_contact_button.dart';
import '../widgets/product_size_selector.dart';

/// Детальная карточка ювелирного изделия.
class ProductDetailScreen extends StatefulWidget {
  const ProductDetailScreen({
    super.key,
    required this.product,
    this.sellerPosMode = false,
    this.onAddToPosCart,
    this.sellerStoreLocationLabel,
  });

  final ProductItem product;
  final bool sellerPosMode;
  final VoidCallback? onAddToPosCart;
  /// Подпись филиала (Инчхон / Ансан) для режима продавца.
  final String? sellerStoreLocationLabel;

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  double? _selectedSize;

  ProductItem get product => widget.product;

  List<double> get _sizes => resolveProductSizes(product);

  bool get _requiresSize => _sizes.isNotEmpty && !widget.sellerPosMode;

  @override
  void initState() {
    super.initState();
    if (_sizes.isNotEmpty && !widget.sellerPosMode) {
      _selectedSize = _sizes.first;
    }
  }

  String _autoDescription(String languageCode) {
    return LocalizedText.productDetailFormat(
      'autoDescription',
      languageCode: languageCode,
      params: {
        'metal': LocalizedText.attribute(product.metal, languageCode: languageCode),
        'insert': LocalizedText.attribute(product.insert, languageCode: languageCode),
        'category':
            LocalizedText.attribute(product.category, languageCode: languageCode),
        'sku': product.sku,
      },
    );
  }

  bool _shouldUseAutoDescription(String languageCode, String direct) {
    if (direct.isEmpty) return true;
    if (product.name.values.any((name) => name.trim() == direct)) return true;
    if (direct == product.localizedName(languageCode).trim()) return true;
    if (languageCode != AppLocaleCodes.ru &&
        LocalizedText.cyrillicText.hasMatch(direct)) {
      return true;
    }
    return false;
  }

  String _productDescriptionText(String languageCode) {
    final notes = product.notes?.trim() ?? '';
    final direct = product.localizedDescription(languageCode).trim();
    final body = _shouldUseAutoDescription(languageCode, direct)
        ? _autoDescription(languageCode)
        : direct;
    if (notes.isEmpty) return body;
    if (body.toLowerCase().contains(notes.toLowerCase())) return body;
    if (body.isEmpty) return notes;
    return '$notes\n$body';
  }

  static String? _finenessLabel(String metal) {
    final match = RegExp(r'\b(375|585|750|925|999)\b').firstMatch(metal);
    return match?.group(1);
  }

  static String _sellerCatalogStatusLabel(String status) {
    return switch (status.trim().toLowerCase()) {
      'active' => 'В наличии',
      'reserved' => 'Бронь',
      'sold' => 'Продано',
      'hidden' => 'Черновик',
      'in_transfer' => 'В трансфере',
      _ => status,
    };
  }

  bool get _sellerCanAddToPos {
    if (product.isOutOfStock) return false;
    final status = product.catalogStatus.trim().toLowerCase();
    if (status == 'in_transfer' ||
        status == 'hidden' ||
        status == 'sold' ||
        status == 'reserved') {
      return false;
    }
    return product.isCatalogPurchasable;
  }

  bool _ensureCanPurchase() {
    if (product.isOutOfStock) return false;
    if (_requiresSize && _selectedSize == null) {
      final lang = context.langCode;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            LocalizedText.productDetail('selectSize', languageCode: lang),
          ),
        ),
      );
      return false;
    }
    return true;
  }

  void _addToCart() {
    if (!_ensureCanPurchase()) return;

    CartScope.of(context).addProduct(
      product: product,
      selectedSize: _selectedSize,
    );

    final lang = context.langCode;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(context.l10n.productAddedToCart),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        action: SnackBarAction(
          label: profileTr(ProfileStringKeys.ok, lang),
          onPressed: () {},
        ),
      ),
    );
  }

  void _buyNow() {
    if (!_ensureCanPurchase()) return;

    final buyNowLine = CartItem.fromProduct(
      product: product,
      selectedSize: _selectedSize?.toString(),
      quantity: 1,
    );

    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => CheckoutScreen(
          productsTotal: buyNowLine.lineTotal,
          checkoutItems: [buyNowLine],
        ),
      ),
    );
  }

  void _onSellerAddToPosCart() {
    final add = widget.onAddToPosCart;
    if (add == null || !_sellerCanAddToPos) return;
    add();
    if (mounted) Navigator.of(context).pop();
  }

  Widget _buildGallery(bool isFavorite, VoidCallback? onFavoriteToggle) {
    return ProductGallery(
      product: product,
      isFavorite: isFavorite,
      onFavoriteToggle: onFavoriteToggle,
      showFavoriteButton: !widget.sellerPosMode,
    );
  }

  Widget? _buildBottomBar() {
    if (widget.sellerPosMode) {
      return _SellerPosActionBar(
        canAdd: _sellerCanAddToPos && widget.onAddToPosCart != null,
        onAddToPosCart: _onSellerAddToPosCart,
      );
    }
    return SafeArea(
      top: false,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Flexible(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: _ProductActionBar(
                metal: product.metal,
                isOutOfStock: product.isOutOfStock,
                onAddToCart: product.isOutOfStock ? null : _addToCart,
                onBuyNow: product.isOutOfStock ? null : _buyNow,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final languageCode = widget.sellerPosMode ? AppLocaleCodes.ru : context.langCode;
    final favorites = widget.sellerPosMode ? null : FavoritesScope.of(context);
    final sizeLabel = productSizeDisplayLabel(
      sizeText: product.sizeText,
      availableSizes: product.availableSizes,
    );
    final fineness = _finenessLabel(product.metal);
    final weightGrams = product.weightGrams;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          widget.sellerPosMode
              ? 'Карточка товара'
              : LocalizedText.attribute(product.category, languageCode: languageCode),
          style: AppTypography.heading(fontSize: 18),
        ),
      ),
      bottomNavigationBar: _buildBottomBar(),
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.only(bottom: 16 + bottomInset),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 8),
                  widget.sellerPosMode
                      ? _buildGallery(false, null)
                      : _buildGallery(
                          favorites!.isFavorite(product),
                          () => favorites.toggleFavorite(product),
                        ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (widget.sellerPosMode) ...[
                          Text(
                            product.sku,
                            style: AppTypography.caption(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 8),
                        ],
                        Text(
                          widget.sellerPosMode
                              ? product.localizedName(AppLocaleCodes.ru)
                              : product.localizedName(languageCode),
                          style: AppTypography.heading(fontSize: 22),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${LocalizedText.attribute(product.metal, languageCode: languageCode)} · ${LocalizedText.attribute(product.insert, languageCode: languageCode)}',
                          style: AppTypography.productMeta().copyWith(fontSize: 14),
                        ),
                        const SizedBox(height: 16),
                        _DetailPriceRow(
                          salePrice: product.salePrice,
                          displayOldPrice: displayOldPriceForProduct(product),
                          discountPercent:
                              displayDiscountPercentForProduct(product),
                        ),
                        if (sizeLabel.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Text(
                            widget.sellerPosMode
                                ? 'Размер: $sizeLabel'
                                : LocalizedText.productDetailFormat(
                                    'sizeLabel',
                                    languageCode: languageCode,
                                    params: {'size': sizeLabel},
                                  ),
                            style: AppTypography.productMeta().copyWith(
                              fontSize: 14,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ],
                        if (!widget.sellerPosMode) ...[
                          const SizedBox(height: 16),
                          const CustomerSupportContactButton(),
                          const SizedBox(height: 20),
                          ProductSizeSelector(
                            sizes: _sizes,
                            selectedSize: _selectedSize,
                            onSizeSelected: (size) {
                              setState(() => _selectedSize = size);
                            },
                            onSizeGuideTap: () {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    LocalizedText.productDetail(
                                      'sizeGuideSoon',
                                      languageCode: languageCode,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                          if (_sizes.isNotEmpty) const SizedBox(height: 20),
                        ] else
                          const SizedBox(height: 20),
                        Text(
                          LocalizedText.productDetail(
                            'description',
                            languageCode: languageCode,
                          ),
                          style: AppTypography.heading(fontSize: 18),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _productDescriptionText(languageCode),
                          style: AppTypography.productMeta().copyWith(
                            fontSize: 14,
                            height: 1.5,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          LocalizedText.productDetail(
                            'specs',
                            languageCode: languageCode,
                          ),
                          style: AppTypography.heading(fontSize: 18),
                        ),
                        const SizedBox(height: 8),
                        if (widget.sellerPosMode &&
                            widget.sellerStoreLocationLabel != null &&
                            widget.sellerStoreLocationLabel!.isNotEmpty)
                          _SpecRow(
                            label: 'Филиал',
                            value: widget.sellerStoreLocationLabel!,
                          ),
                        if (widget.sellerPosMode)
                          _SpecRow(
                            label: 'Статус',
                            value: _sellerCatalogStatusLabel(product.catalogStatus),
                          ),
                        _SpecRow(
                          label: LocalizedText.productDetail(
                            'category',
                            languageCode: languageCode,
                          ),
                          value: LocalizedText.attribute(
                            product.category,
                            languageCode: languageCode,
                          ),
                        ),
                        _SpecRow(
                          label: LocalizedText.productDetail(
                            'metal',
                            languageCode: languageCode,
                          ),
                          value: LocalizedText.attribute(
                            product.metal,
                            languageCode: languageCode,
                          ),
                        ),
                        if (widget.sellerPosMode)
                          _SpecRow(
                            label: 'Проба',
                            value: fineness ?? '—',
                          ),
                        if (widget.sellerPosMode &&
                            weightGrams != null &&
                            weightGrams > 0)
                          _SpecRow(
                            label: 'Вес, г',
                            value: weightGrams.toStringAsFixed(2),
                          ),
                        _SpecRow(
                          label: LocalizedText.productDetail(
                            'insert',
                            languageCode: languageCode,
                          ),
                          value: LocalizedText.attribute(
                            product.insert,
                            languageCode: languageCode,
                          ),
                        ),
                        _SpecRow(
                          label: LocalizedText.productDetail(
                            'sku',
                            languageCode: languageCode,
                          ),
                          value: product.sku,
                        ),
                        if (!widget.sellerPosMode)
                          _SpecRow(
                            label: LocalizedText.productDetail(
                              'stock',
                              languageCode: languageCode,
                            ),
                            value: product.isOutOfStock
                                ? '0'
                                : '${product.stockQuantity}',
                          ),
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DetailPriceRow extends StatelessWidget {
  const _DetailPriceRow({
    required this.salePrice,
    required this.displayOldPrice,
    required this.discountPercent,
  });

  final int salePrice;
  final int displayOldPrice;
  final int discountPercent;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (discountPercent > 0)
                KrwText(
                  amount: displayOldPrice,
                  style: AppTypography.price(
                    fontSize: 16,
                    color: Colors.grey,
                    fontWeight: FontWeight.w400,
                  ),
                  decoration: TextDecoration.lineThrough,
                  decorationColor: Colors.grey,
                ),
              if (discountPercent > 0) const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: KrwText(
                  amount: salePrice,
                  style: AppTypography.price(
                    fontSize: 28,
                    color: AppColors.accent,
                    fontWeight: FontWeight.bold,
                  ),
                  digitStyle: AppTypography.price(
                    fontSize: 28,
                    color: AppColors.accent,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (discountPercent > 0)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.saleBadge,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              '-$discountPercent%',
              style: AppTypography.caption(
                color: AppColors.textOnPrimary,
                fontWeight: FontWeight.w700,
              ).copyWith(fontSize: 12),
            ),
          ),
      ],
    );
  }
}

class _SpecRow extends StatelessWidget {
  const _SpecRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 96,
            child: Text(label, style: AppTypography.productMeta()),
          ),
          Expanded(
            child: Text(
              value,
              style: AppTypography.caption(fontWeight: FontWeight.w500)
                  .copyWith(fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

class _SellerPosActionBar extends StatelessWidget {
  const _SellerPosActionBar({
    required this.canAdd,
    required this.onAddToPosCart,
  });

  final bool canAdd;
  final VoidCallback onAddToPosCart;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.background,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: SizedBox(
            width: double.infinity,
            height: 48,
            child: canAdd
                ? FilledButton.icon(
                    onPressed: onAddToPosCart,
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF1B5E20),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.add_shopping_cart_outlined),
                    label: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'Добавить в POS-корзину',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  )
                : const SizedBox(
                    height: 48,
                    width: double.infinity,
                    child: OutOfStockPlaque(height: 48),
                  ),
          ),
        ),
      ),
    );
  }
}

class _ProductActionBar extends StatelessWidget {
  const _ProductActionBar({
    required this.metal,
    required this.isOutOfStock,
    required this.onAddToCart,
    required this.onBuyNow,
  });

  final String? metal;
  final bool isOutOfStock;
  final VoidCallback? onAddToCart;
  final VoidCallback? onBuyNow;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: const BoxDecoration(
        color: AppColors.background,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: isOutOfStock
          ? const SizedBox(
              height: 48,
              width: double.infinity,
              child: OutOfStockPlaque(height: 48),
            )
          : LayoutBuilder(
              builder: (context, constraints) {
                final narrow = constraints.maxWidth < 340;
                final addBtn = Expanded(
                  child: SizedBox(
                    height: 48,
                    child: OutlinedButton(
                      onPressed: onAddToCart,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primary,
                        side: const BorderSide(color: AppColors.primary),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        textStyle: AppTypography.caption(
                          fontWeight: FontWeight.w700,
                        ).copyWith(fontSize: 13),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(l10n.addToCart),
                      ),
                    ),
                  ),
                );
                final buyBtn = Expanded(
                  child: SizedBox(
                    height: 48,
                    child: JewelryPurchaseButton(
                      label: l10n.buyNow,
                      onPressed: onBuyNow,
                      metal: metal,
                      height: 48,
                      borderRadius: 12,
                      useAccentClassic: true,
                      textStyle: AppTypography.caption(
                        fontWeight: FontWeight.w700,
                      ).copyWith(fontSize: 13),
                    ),
                  ),
                );
                if (narrow) {
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(children: [addBtn]),
                      const SizedBox(height: 8),
                      Row(children: [buyBtn]),
                    ],
                  );
                }
                return Row(
                  children: [
                    addBtn,
                    const SizedBox(width: 12),
                    buyBtn,
                  ],
                );
              },
            ),
    );
  }
}