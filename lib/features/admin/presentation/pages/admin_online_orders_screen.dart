import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/krw_text.dart';
import '../../../profile/domain/models/order_item.dart';
import '../../../profile/domain/models/user_profile.dart';
import '../../../../core/services/database_service.dart';

/// Онлайн-заказы приложения (read-only, статусы из Supabase).
class AdminOnlineOrdersScreen extends StatefulWidget {
  const AdminOnlineOrdersScreen({super.key, this.database});

  final DatabaseService? database;

  @override
  State<AdminOnlineOrdersScreen> createState() =>
      _AdminOnlineOrdersScreenState();
}

class _AdminOnlineOrdersScreenState extends State<AdminOnlineOrdersScreen> {
  late final DatabaseService _database =
      widget.database ?? DatabaseService.create();
  List<OrderItem> _orders = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadOrders());
  }

  Future<void> _loadOrders() async {
    if (!mounted) return;
    setState(() => _loading = true);
    try {
      final loaded = await _database.getAllOrders(UserRole.admin);
      if (!mounted) return;
      setState(() {
        _orders = loaded;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _loadOrders,
      child: _loading && _orders.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: const [
                SizedBox(height: 200),
                Center(child: CircularProgressIndicator()),
              ],
            )
          : _orders.isEmpty
              ? ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: const [
                    SizedBox(height: 120),
                    Center(child: Text('Онлайн-заказов пока нет')),
                  ],
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
                  itemCount: _orders.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    return _AdminOnlineOrderCard(order: _orders[index]);
                  },
                ),
    );
  }
}

class _AdminOnlineOrderCard extends StatelessWidget {
  const _AdminOnlineOrderCard({required this.order});

  final OrderItem order;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  order.id,
                  style: AppTypography.caption(fontWeight: FontWeight.w700)
                      .copyWith(fontSize: 12),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  order.status.label,
                  style: AppTypography.caption(fontWeight: FontWeight.w600)
                      .copyWith(fontSize: 12, color: AppColors.accent),
                  textAlign: TextAlign.end,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            order.productName,
            style: AppTypography.productName(),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 6),
          Text(
            'Клиент: ${order.customerName}',
            style: AppTypography.productMeta(),
          ),
          if (order.hasSellerAttribution) ...[
            const SizedBox(height: 6),
            Text(
              'Продавец: ${order.sellerAttributionLabel}',
              style: AppTypography.productMeta().copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  order.dateLabel,
                  style: AppTypography.productMeta(),
                ),
              ),
              KrwText(
                amount: order.amount,
                style: AppTypography.price(
                  fontSize: 14,
                  color: AppColors.textPrimary,
                ),
                digitStyle: AppTypography.price(
                  fontSize: 14,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          if (order.hasShippingAddress) ...[
            const SizedBox(height: 12),
            Text(
              'Доставка (KR)',
              style: AppTypography.caption(fontWeight: FontWeight.w700)
                  .copyWith(fontSize: 13),
            ),
            const SizedBox(height: 6),
            Text(
              order.formattedShippingAddressKr,
              style: AppTypography.productMeta().copyWith(height: 1.45),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: () {
                  Clipboard.setData(
                    ClipboardData(text: order.formattedShippingAddressKr),
                  );
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Адрес скопирован'),
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                },
                icon: const Icon(Icons.copy_rounded, size: 18),
                label: const Text('Скопировать адрес'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.accent,
                  side: const BorderSide(color: AppColors.accent),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}