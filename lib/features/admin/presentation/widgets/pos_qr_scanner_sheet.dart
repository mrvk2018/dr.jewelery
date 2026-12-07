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
    bool allowCrossBranchScan = false,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.cardBackground,
      builder: (ctx) => _PosQrScannerHost(
        cart: cart,
        database: database,
        staffStoreCode: staffStoreCode,
        allowCrossBranchScan: allowCrossBranchScan,
      ),
    );
  }
}

class _PosQrScannerHost extends StatefulWidget {
  const _PosQrScannerHost({
    required this.cart,
    required this.database,
    required this.staffStoreCode,
    required this.allowCrossBranchScan,
  });

  final PosCartController cart;
  final DatabaseService database;
  final String staffStoreCode;
  final bool allowCrossBranchScan;

  @override
  State<_PosQrScannerHost> createState() => _PosQrScannerHostState();
}

class _PosQrScannerHostState extends State<_PosQrScannerHost> {
  String? _scanStatusMessage;
  bool _scanStatusError = false;

  late final _PosScanSession _session = _PosScanSession(
    cart: widget.cart,
    database: widget.database,
    staffStoreCode: widget.staffStoreCode,
    allowCrossBranchScan: widget.allowCrossBranchScan,
  );

  void _reportScanStatus(String message, {bool error = false}) {
    if (!mounted) return;
    setState(() {
      _scanStatusMessage = message;
      _scanStatusError = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    return UniversalQrScannerSheet(
      title: 'POS · сканирование',
      cameraEnabled: false,
      onScan: (payload) => _session.handleScan(
        context,
        payload,
        onStatus: _reportScanStatus,
      ),
      footer: _PosScanLiveFooter(cart: widget.cart),
      scanFeedback: _buildScanStatusBanner(),
    );
  }

  Widget? _buildScanStatusBanner() {
    final message = _scanStatusMessage;
    if (message == null || message.isEmpty) return null;
    final bg = _scanStatusError
        ? AppColors.saleRed.withValues(alpha: 0.12)
        : const Color(0xFF1B5E20).withValues(alpha: 0.12);
    final border = _scanStatusError ? AppColors.saleRed : const Color(0xFF1B5E20);
    final icon =
        _scanStatusError ? Icons.error_outline : Icons.check_circle_outline;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: border, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  message,
                  style: AppTypography.productMeta().copyWith(
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                    height: 1.3,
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

class _PosScanSession {
  _PosScanSession({
    required this.cart,
    required this.database,
    required this.staffStoreCode,
    required this.allowCrossBranchScan,
  });

  final PosCartController cart;
  final DatabaseService database;
  final String staffStoreCode;
  final bool allowCrossBranchScan;

  Future<void> handleScan(
    BuildContext context,
    String payload, {
    required void Function(String message, {bool error}) onStatus,
  }) async {
    final parsed = JewelryQrParser.parse(payload);
    final lookup = parsed.lookupKey;
    if (lookup.isEmpty) {
      const msg = 'Пустой QR — товар не добавлен';
      onStatus(msg, error: true);
      if (context.mounted) showAdminToast(context, msg, error: true);
      return;
    }

    final row = await database.fetchProductRowForPosLookup(lookup);
    if (!context.mounted) return;
    if (row == null) {
      const msg = 'Товар не найден в базе';
      onStatus(msg, error: true);
      showAdminToast(context, msg, error: true);
      return;
    }

    final status = row['status']?.toString().trim().toLowerCase() ?? '';
    final sku = row['sku']?.toString() ?? '';
    if (status == 'sold') {
      final msg = 'Уже продано: $sku';
      onStatus(msg, error: true);
      showAdminToast(context, msg, error: true);
      return;
    }
    if (status == 'reserved') {
      final msg = 'Изделие в брони: $sku';
      onStatus(msg, error: true);
      showAdminToast(context, msg, error: true);
      return;
    }
    if (status == 'in_transfer') {
      final msg = 'Товар в трансфере: $sku';
      onStatus(msg, error: true);
      showAdminToast(context, msg, error: true);
      return;
    }

    final productId = row['id']?.toString() ?? '';
    if (productId.isNotEmpty && cart.containsProduct(productId)) {
      final msg = 'Уже в POS-корзине: $sku';
      onStatus(msg);
      showAdminToast(context, msg);
      return;
    }

    final productStore = storeLocationCodeFromProductRow(row);
    final staff = staffStoreCode.trim().toUpperCase();
    final branchMismatch = productStore != StoreLocationCode.unselected &&
        productStore != staff;
    if (branchMismatch) {
      if (allowCrossBranchScan) {
        final productBranch = storeLocationDisplayLabel(productStore);
        final staffBranch = storeLocationDisplayLabel(staff);
        final proceed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Другой филиал'),
            content: Text(
              'Бирка $sku числится в «$productBranch», '
              'а магазин смены — «$staffBranch».\n\n'
              'Добавить в POS-корзину всё равно?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Отмена'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Добавить всё равно'),
              ),
            ],
          ),
        );
        if (proceed != true || !context.mounted) {
          onStatus(
            'Отменено: другой филиал ($productBranch): $sku',
            error: true,
          );
          return;
        }
      } else {
        final msg =
            'Другой филиал (${storeLocationDisplayLabel(productStore)}): $sku';
        onStatus(msg, error: true);
        showAdminToast(context, msg, error: true);
        return;
      }
    }

    try {
      final product = ProductItem.fromJson(
        CloudDatabaseService.productRowToClientJson(row),
      );
      if (!product.isCatalogPurchasable || product.isOutOfStock) {
        final msg = 'Недоступно для продажи: $sku';
        onStatus(msg, error: true);
        showAdminToast(context, msg, error: true);
        return;
      }
      cart.addToCart(product);
      _PosScanLiveFooterState.notifyLastProduct(product);
      final okMsg = branchMismatch && allowCrossBranchScan
          ? 'В корзине (другой филиал): $sku'
          : 'В корзине: $sku';
      onStatus(okMsg);
      showAdminToast(context, okMsg);
    } catch (error) {
      final msg = 'Ошибка добавления: $error';
      onStatus(msg, error: true);
      showAdminToast(context, msg, error: true);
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