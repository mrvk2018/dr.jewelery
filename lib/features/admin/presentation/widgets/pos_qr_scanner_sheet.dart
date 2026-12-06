import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../core/l10n/localized_text.dart';
import '../../../../core/services/database_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/store_location_utils.dart';
import '../../../../core/widgets/krw_text.dart';
import '../../../../shared/models/product_item.dart';
import '../../../../utils/jewelry_qr_parser.dart';
import '../../../../widgets/universal_qr_scanner_sheet.dart';
import '../../application/pos_cart_controller.dart';
import '../widgets/admin_pos_cart_sheet.dart';
import '../widgets/admin_toast.dart';

class PosQrScannerSheet {
  static Future<void> open({
    required BuildContext context,
    required PosCartController cart,
    required DatabaseService database,
    String staffStoreCode = StoreLocationCode.icn,
  }) {
    final session = _PosScanSession(
      cart: cart,
      database: database,
      staffStoreCode: staffStoreCode,
    );
    return UniversalQrScannerSheet.show(
      context,
      title: 'POS · сканирование',
      cameraEnabled: false,
      onScan: (payload) => session.handleScan(context, payload),
      footer: _PosScanLiveFooter(cart: cart),
    );
  }
}

class _PosScanSession {
  _PosScanSession({
    required this.cart,
    required this.database,
    required this.staffStoreCode,
  });

  final PosCartController cart;
  final DatabaseService database;
  final String staffStoreCode;

  Future<void> handleScan(BuildContext context, String payload) async {
    final parsed = JewelryQrParser.parse(payload);
    final lookup = parsed.lookupKey;
    if (lookup.isEmpty) {
      if (context.mounted) {
        showAdminToast(context, 'Пустой QR', error: true);
      }
      return;
    }

    final row = await database.fetchProductRowForPosLookup(lookup);
    if (!context.mounted) return;
    if (row == null) {
      showAdminToast(context, 'Товар не найден', error: true);
      return;
    }

    final status = row['status']?.toString().trim().toLowerCase() ?? '';
    final sku = row['sku']?.toString() ?? '';
    if (status == 'sold') {
      showAdminToast(context, 'Уже продано: $sku', error: true);
      return;
    }
    if (status == 'reserved') {
      showAdminToast(context, 'Изделие в брони: $sku', error: true);
      return;
    }
    if (status == 'in_transfer') {
      showAdminToast(context, 'Товар в трансфере: $sku', error: true);
      return;
    }

    final productId = row['id']?.toString() ?? '';
    if (productId.isNotEmpty && cart.containsProduct(productId)) {
      showAdminToast(context, 'Уже в POS-корзине: $sku');
      return;
    }

    final productStore = storeLocationCodeFromProductRow(row);
    if (productStore != StoreLocationCode.unselected &&
        productStore != staffStoreCode.toUpperCase()) {
      showAdminToast(
        context,
        'Другой филиал (${storeLocationDisplayLabel(productStore)}): $sku',
        error: true,
      );
      return;
    }

    try {
      final product = ProductItem.fromJson(
        CloudDatabaseService.productRowToClientJson(row),
      );
      if (!product.isCatalogPurchasable || product.isOutOfStock) {
        showAdminToast(context, 'Недоступно для продажи: $sku', error: true);
        return;
      }
      cart.addToCart(product);
      _PosScanLiveFooterState.notifyLastProduct(product);
      showAdminToast(context, 'В корзине: $sku');
    } catch (error) {
      showAdminToast(context, 'Ошибка: $error', error: true);
    }
  }
}

/// Живая плашка корзины + последний удачный скан.
class _PosScanLiveFooter extends StatefulWidget {
  const _PosScanLiveFooter({required this.cart});

  final PosCartController cart;

  @override
  State<_PosScanLiveFooter> createState() => _PosScanLiveFooterState();
}

class _PosScanLiveFooterState extends State<_PosScanLiveFooter> {
  static final List<VoidCallback> _lastProductListeners = [];
  static ProductItem? _lastProduct;

  static void notifyLastProduct(ProductItem product) {
    _lastProduct = product;
    for (final listener in List<VoidCallback>.from(_lastProductListeners)) {
      listener();
    }
  }

  @override
  void initState() {
    super.initState();
    _lastProductListeners.add(_onLastProduct);
    widget.cart.addListener(_onCart);
  }

  @override
  void dispose() {
    _lastProductListeners.remove(_onLastProduct);
    widget.cart.removeListener(_onCart);
    super.dispose();
  }

  void _onLastProduct() {
    if (mounted) setState(() {});
  }

  void _onCart() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final lines = widget.cart.items;
    final last = _lastProduct;
    final lastUrls =
        last != null ? posCartProductImageUrls(last) : const <String>[];

    return Container(
      color: AppColors.cardBackground,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      constraints: const BoxConstraints(maxHeight: 280),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (last != null) ...[
            Text(
              'Последний скан',
              style: AppTypography.heading(fontSize: 13),
            ),
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: SizedBox(
                    width: 56,
                    height: 56,
                    child: lastUrls.isNotEmpty
                        ? CachedNetworkImage(
                            imageUrl: lastUrls.first,
                            fit: BoxFit.cover,
                            placeholder: (_, _) => const ColoredBox(
                              color: Color(0xFFF2F2F2),
                              child: Center(
                                child: SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                              ),
                            ),
                            errorWidget: (_, _, _) => const Icon(
                              Icons.image_not_supported_outlined,
                              size: 22,
                            ),
                          )
                        : const ColoredBox(
                            color: Color(0xFFF2F2F2),
                            child: Icon(Icons.image_outlined, size: 22),
                          ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        last.sku,
                        style: AppTypography.productMeta().copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        LocalizedText.resolve(last.name, languageCode: 'ru'),
                        style: AppTypography.productMeta(),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (last.weightGrams != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          '${last.weightGrams!.toStringAsFixed(2)} г',
                          style: AppTypography.productMeta(),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const Divider(height: 16),
          ],
          Row(
            children: [
              Text(
                'POS-корзина',
                style: AppTypography.heading(fontSize: 14),
              ),
              const Spacer(),
              KrwText(
                amount: widget.cart.totalFinalKrw,
                style: AppTypography.heading(fontSize: 16),
                digitStyle: AppTypography.heading(fontSize: 16),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (lines.isEmpty)
            Text(
              'Сканируйте бирки…',
              style: AppTypography.productMeta(),
            )
          else
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: lines.length,
                separatorBuilder: (_, __) => const Divider(height: 8),
                itemBuilder: (context, index) {
                  final line = lines[index];
                  return Row(
                    children: [
                      Expanded(
                        child: Text(
                          line.product.sku,
                          style: AppTypography.productMeta().copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      KrwText(
                        amount: line.finalPriceKrw,
                        style: AppTypography.productMeta(),
                        digitStyle: AppTypography.productMeta(),
                      ),
                      IconButton(
                        tooltip: 'Удалить',
                        visualDensity: VisualDensity.compact,
                        onPressed: () =>
                            widget.cart.removeFromCart(line.product.id),
                        icon: const Icon(Icons.close, size: 18),
                      ),
                    ],
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}