import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/won_format.dart';
import '../../../../core/widgets/krw_text.dart';
import '../../../payment/data/toss_payment_confirmation_service.dart';
import '../../../profile/domain/models/order_item.dart';
import '../../../../core/services/database_service.dart';
import '../../domain/models/staff_toss_order_draft.dart';
import '../theme/online_order_packed_palette.dart';

class AdminOnlineOrdersScreen extends StatefulWidget {
  const AdminOnlineOrdersScreen({
    super.key,
    this.database,
    this.packedByLabel = 'Админ',
    this.onOrdersChanged,
  });

  final DatabaseService? database;
  final String packedByLabel;
  final VoidCallback? onOrdersChanged;

  @override
  State<AdminOnlineOrdersScreen> createState() =>
      AdminOnlineOrdersScreenState();
}

class AdminOnlineOrdersScreenState extends State<AdminOnlineOrdersScreen>
    with SingleTickerProviderStateMixin {
  late final DatabaseService _database =
      widget.database ?? DatabaseService.create();
  late final TabController _tabController;
  final _tossConfirmation = TossPaymentConfirmationService();

  List<OrderItem> _orders = const [];
  List<StaffTossOrderDraft> _drafts = const [];
  bool _loadingOrders = true;
  bool _loadingDrafts = true;
  final Set<String> _reconcilingDraftIds = {};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) => reload());
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> reload() async {
    await Future.wait([_loadOrders(), _loadDrafts()]);
  }

  Future<void> _loadOrders() async {
    if (!mounted) return;
    setState(() => _loadingOrders = true);
    try {
      final loaded = await _database.getOnlineOrdersForStaff();
      if (!mounted) return;
      setState(() {
        _orders = loaded;
        _loadingOrders = false;
      });
      widget.onOrdersChanged?.call();
    } catch (_) {
      if (mounted) setState(() => _loadingOrders = false);
    }
  }

  Future<void> _loadDrafts() async {
    if (!mounted) return;
    setState(() => _loadingDrafts = true);
    try {
      final loaded = await _database.getRecentTossDraftsForStaff();
      if (!mounted) return;
      setState(() {
        _drafts = loaded;
        _loadingDrafts = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingDrafts = false);
    }
  }

  Future<void> _togglePacked(OrderItem order, bool packed) async {
    final ok = await _database.setOnlineOrderPacked(
      orderId: order.id,
      isPacked: packed,
      packedBy: widget.packedByLabel,
    );
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Не удалось сохранить статус упаковки')),
      );
      return;
    }
    await _loadOrders();
  }

  String _formatReconcileSnackBar(Map<String, dynamic> payload) {
    if (!_tossConfirmation.isNotPaid(payload)) {
      return payload['error']?.toString() ?? 'Не удалось проверить оплату';
    }
    final status = payload['tossPaymentStatus']?.toString().trim();
    final failCode = payload['failCode']?.toString().trim() ??
        _tossFailCodeFromDetails(payload['details']);
    final failMessage = payload['failMessage']?.toString().trim() ??
        _tossFailMessageFromDetails(payload['details']);

    if (status != null && status.isNotEmpty) {
      final buf = StringBuffer('Статус Toss: $status');
      if (failCode != null && failCode.isNotEmpty) {
        buf.write(' · [$failCode]');
      }
      if (failMessage != null && failMessage.isNotEmpty) {
        buf.write(': $failMessage');
      }
      return buf.toString();
    }
    if (failCode != null && failCode.isNotEmpty) {
      final msg = failMessage != null && failMessage.isNotEmpty
          ? ': $failMessage'
          : '';
      return 'Отказ Toss [$failCode]$msg';
    }
    return 'Оплата в Toss не найдена';
  }

  String? _tossFailCodeFromDetails(Object? details) {
    if (details is Map) {
      final code = details['code']?.toString().trim();
      if (code != null && code.isNotEmpty) return code;
    }
    return null;
  }

  String? _tossFailMessageFromDetails(Object? details) {
    if (details is Map) {
      final message = details['message']?.toString().trim();
      if (message != null && message.isNotEmpty) return message;
    }
    return null;
  }

  Future<void> _reconcileDraft(StaffTossOrderDraft draft) async {
    final id = draft.id.trim();
    if (id.isEmpty || _reconcilingDraftIds.contains(id)) return;
    setState(() => _reconcilingDraftIds.add(id));
    try {
      final payload =
          await _tossConfirmation.reconcilePaymentViaEdgeFunction(
        orderId: id,
      );
      if (!mounted) return;
      if (_tossConfirmation.isSuccessful(payload)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Оплата подтверждена в Toss')),
        );
        await Future.wait([_loadOrders(), _loadDrafts()]);
        return;
      }
      final message = _formatReconcileSnackBar(payload);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
      await _loadDrafts();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Ошибка: $error')),
      );
    } finally {
      if (mounted) {
        setState(() => _reconcilingDraftIds.remove(id));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Material(
          color: AppColors.cardBackground,
          child: TabBar(
            controller: _tabController,
            labelStyle: AppTypography.caption(fontWeight: FontWeight.w700),
            tabs: const [
              Tab(text: 'Онлайн-заказы'),
              Tab(text: 'Ожидают подтверждения Toss'),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              RefreshIndicator(
                onRefresh: _loadOrders,
                child: _buildOrdersTab(),
              ),
              RefreshIndicator(
                onRefresh: _loadDrafts,
                child: _buildDraftsTab(),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildOrdersTab() {
    if (_loadingOrders && _orders.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: const [
          SizedBox(height: 200),
          Center(child: CircularProgressIndicator()),
        ],
      );
    }
    if (_orders.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: const [
          SizedBox(height: 120),
          Center(child: Text('Онлайн-заказов пока нет')),
        ],
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
      itemCount: _orders.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        return _StaffOnlineOrderCard(
          order: _orders[index],
          onPackedChanged: _togglePacked,
        );
      },
    );
  }

  Widget _buildDraftsTab() {
    if (_loadingDrafts && _drafts.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: const [
          SizedBox(height: 200),
          Center(child: CircularProgressIndicator()),
        ],
      );
    }
    if (_drafts.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: const [
          SizedBox(height: 120),
          Center(child: Text('Нет черновиков Toss за последние 24 часа')),
        ],
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
      itemCount: _drafts.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final draft = _drafts[index];
        final busy = _reconcilingDraftIds.contains(draft.id);
        return _TossDraftStaffCard(
          draft: draft,
          busy: busy,
          onReconcile: () => _reconcileDraft(draft),
        );
      },
    );
  }
}

class _StaffOnlineOrderCard extends StatelessWidget {
  const _StaffOnlineOrderCard({
    required this.order,
    required this.onPackedChanged,
  });

  final OrderItem order;
  final Future<void> Function(OrderItem order, bool packed) onPackedChanged;

  @override
  Widget build(BuildContext context) {
    final packed = order.isPacked;
    final lines = order.itemsSnapshot.isNotEmpty
        ? order.itemsSnapshot
        : [
            OrderLineSnapshot(
              id: order.id,
              sku: '—',
              title: order.productName,
              priceKrw: order.productsTotalKrw > 0
                  ? order.productsTotalKrw
                  : order.amount,
            ),
          ];

    return Container(
      decoration: BoxDecoration(
        color: packed
            ? OnlineOrderPackedPalette.background
            : AppColors.cardBackground,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: packed
              ? OnlineOrderPackedPalette.border
              : AppColors.border,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (packed)
            Container(
              width: 4,
              decoration: const BoxDecoration(
                color: OnlineOrderPackedPalette.accent,
                borderRadius: BorderRadius.horizontal(
                  left: Radius.circular(12),
                ),
              ),
            ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _DeliveryBadge(pickup: order.isPickupDelivery),
                      const Spacer(),
                      Text(
                        order.dateLabel,
                        style: AppTypography.productMeta(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '#${order.id}',
                    style: AppTypography.caption(fontWeight: FontWeight.w700)
                        .copyWith(fontSize: 11),
                  ),
                  const SizedBox(height: 10),
                  ...lines.map((line) => _OrderLineTile(line: line)),
                  const Divider(height: 24),
                  _InfoRow(label: 'Клиент', value: order.customerName),
                  _PhoneRow(phone: order.displayCustomerPhone),
                  if (!order.isPickupDelivery && order.hasShippingAddress) ...[
                    const SizedBox(height: 8),
                    Text(
                      order.formattedShippingAddressKr,
                      style: AppTypography.productMeta().copyWith(height: 1.45),
                    ),
                    TextButton.icon(
                      onPressed: () => _copy(
                        context,
                        order.formattedShippingAddressKr,
                        'Адрес скопирован',
                      ),
                      icon: const Icon(Icons.copy_rounded, size: 18),
                      label: const Text('Скопировать адрес'),
                    ),
                  ],
                  if (order.hasSellerAttribution) ...[
                    const SizedBox(height: 6),
                    _InfoRow(
                      label: 'Продавец',
                      value: order.sellerAttributionLabel,
                    ),
                  ],
                  if (order.paymentMethod.trim().isNotEmpty)
                    _InfoRow(label: 'Оплата', value: order.paymentMethod),
                  if (order.discountKrw > 0)
                    _InfoRow(
                      label: 'Скидка',
                      value: '- ${formatWon(order.discountKrw)}',
                    ),
                  if (order.bonusUsedKrw > 0)
                    _InfoRow(
                      label: 'Бонусы',
                      value: '- ${formatWon(order.bonusUsedKrw)}',
                    ),
                  _InfoRow(
                    label: 'Доставка',
                    value: formatWon(order.deliveryFeeKrw),
                  ),
                  Row(
                    children: [
                      Text(
                        'Итого',
                        style: AppTypography.heading(fontSize: 15),
                      ),
                      const Spacer(),
                      KrwText(
                        amount: order.amount,
                        style: AppTypography.price(fontSize: 16),
                        digitStyle: AppTypography.price(fontSize: 16),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Товар упакован'),
                    value: packed,
                    onChanged: (value) => onPackedChanged(order, value),
                  ),
                  if (packed &&
                      (order.packedBy.isNotEmpty || order.packedAt != null))
                    Text(
                      'Упаковал: ${order.packedBy.isNotEmpty ? order.packedBy : '—'}'
                      '${order.packedAtLabel.isNotEmpty ? ' · ${order.packedAtLabel}' : ''}',
                      style: AppTypography.productMeta().copyWith(
                        color: const Color(0xFF166534),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  static void _copy(BuildContext context, String text, String message) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }
}

class _OrderLineTile extends StatelessWidget {
  const _OrderLineTile({required this.line});

  final OrderLineSnapshot line;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              width: 72,
              height: 72,
              child: line.imageUrl != null && line.imageUrl!.trim().isNotEmpty
                  ? Image.network(
                      line.imageUrl!.trim(),
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined),
                    )
                  : ColoredBox(
                      color: AppColors.border.withValues(alpha: 0.35),
                      child: const Icon(Icons.image_outlined),
                    ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(line.title, style: AppTypography.productName()),
                Text('SKU: ${line.sku}', style: AppTypography.productMeta()),
                if (line.metal != null && line.metal!.trim().isNotEmpty)
                  Text('Металл: ${line.metal}', style: AppTypography.productMeta()),
                if (line.insert != null && line.insert!.trim().isNotEmpty)
                  Text('Вставка: ${line.insert}', style: AppTypography.productMeta()),
                if (line.weightGrams != null)
                  Text(
                    'Вес: ${line.weightGrams} г',
                    style: AppTypography.productMeta(),
                  ),
                if (line.size != null && line.size!.trim().isNotEmpty)
                  Text('Размер: ${line.size}', style: AppTypography.productMeta()),
                KrwText(
                  amount: line.priceKrw,
                  style: AppTypography.price(fontSize: 14),
                  digitStyle: AppTypography.price(fontSize: 14),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DeliveryBadge extends StatelessWidget {
  const _DeliveryBadge({required this.pickup});

  final bool pickup;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: pickup
            ? AppColors.accent.withValues(alpha: 0.15)
            : AppColors.primary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        pickup ? 'Самовывоз' : 'Доставка (KR)',
        style: AppTypography.caption(fontWeight: FontWeight.w800),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: RichText(
        text: TextSpan(
          style: AppTypography.productMeta(),
          children: [
            TextSpan(
              text: '$label: ',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            TextSpan(text: value),
          ],
        ),
      ),
    );
  }
}

class _PhoneRow extends StatelessWidget {
  const _PhoneRow({required this.phone});

  final String phone;

  @override
  Widget build(BuildContext context) {
    final trimmed = phone.trim();
    if (trimmed.isEmpty) {
      return const _InfoRow(label: 'Телефон', value: '—');
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(child: _InfoRow(label: 'Телефон', value: trimmed)),
        IconButton(
          tooltip: 'Скопировать телефон',
          onPressed: () {
            Clipboard.setData(ClipboardData(text: trimmed));
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Телефон скопирован')),
            );
          },
          icon: const Icon(Icons.copy_rounded, size: 20),
        ),
      ],
    );
  }
}

class _TossDraftStaffCard extends StatelessWidget {
  const _TossDraftStaffCard({
    required this.draft,
    required this.busy,
    required this.onReconcile,
  });

  final StaffTossOrderDraft draft;
  final bool busy;
  final VoidCallback onReconcile;

  @override
  Widget build(BuildContext context) {
    final created = draft.createdAt.toLocal();
    final dateLabel =
        '${created.day.toString().padLeft(2, '0')}.'
        '${created.month.toString().padLeft(2, '0')} '
        '${created.hour.toString().padLeft(2, '0')}:'
        '${created.minute.toString().padLeft(2, '0')}';

    return Container(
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
            children: [
              Text(
                draft.status.toUpperCase(),
                style: AppTypography.caption(
                  fontWeight: FontWeight.w800,
                  color: draft.status == 'failed'
                      ? AppColors.saleRed
                      : AppColors.accent,
                ),
              ),
              const Spacer(),
              Text(dateLabel, style: AppTypography.productMeta()),
            ],
          ),
          const SizedBox(height: 8),
          Text(draft.productLabel, style: AppTypography.productName()),
          if (draft.customerName.isNotEmpty)
            _InfoRow(label: 'Клиент', value: draft.customerName),
          if (draft.customerPhone.isNotEmpty)
            _PhoneRow(phone: draft.customerPhone),
          if (draft.tossDiagnosticsLabel != null) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.border),
              ),
              child: Text(
                draft.tossDiagnosticsLabel!,
                style: AppTypography.caption(
                  fontWeight: FontWeight.w600,
                  color: draft.status == 'failed'
                      ? AppColors.saleRed
                      : AppColors.textSecondary,
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),
          KrwText(
            amount: draft.calculatedAmount,
            style: AppTypography.price(fontSize: 15),
            digitStyle: AppTypography.price(fontSize: 15),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: busy ? null : onReconcile,
              child: busy
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Проверить оплату в Toss'),
            ),
          ),
        ],
      ),
    );
  }
}