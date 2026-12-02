import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';
import '../core/utils/won_format.dart';
import '../core/widgets/krw_text.dart';
import '../features/admin/presentation/widgets/admin_pos_cart_sheet.dart';
import '../features/admin/presentation/widgets/admin_toast.dart';
import '../features/admin/presentation/widgets/admin_product_photo_preview.dart';
import '../models/sales_history_row.dart';
import '../services/sales_history_service.dart';

DateTime _kstNow() => DateTime.now().toUtc().add(const Duration(hours: 9));

String _isoDateKst(DateTime date) {
  final y = date.year.toString().padLeft(4, '0');
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

DateTimeRange defaultSalesHistoryRangeKst() {
  final kst = _kstNow();
  final start = DateTime(kst.year, kst.month, kst.day);
  final end = DateTime(kst.year, kst.month, kst.day);
  return DateTimeRange(start: start, end: end);
}

String formatSalesRangeLabel(DateTimeRange range) {
  final fmt = DateFormat('d MMM y', 'ru');
  return '${fmt.format(range.start)} — ${fmt.format(range.end)}';
}

String formatSoldAtKst(SalesHistoryRow row) {
  final utc = row.soldAtUtc;
  if (utc != null) {
    final kst = utc.add(const Duration(hours: 9));
    return DateFormat('yyyy-MM-dd HH:mm').format(kst);
  }
  final dateOnly = row.soldDateKst?.trim();
  if (dateOnly != null && dateOnly.isNotEmpty) return dateOnly;
  return '—';
}

String salesStorePointLabel(String? code) {
  final raw = code?.trim().toUpperCase() ?? '';
  if (raw == 'ICN') return 'Инчхон (ICN)';
  if (raw == 'ANS') return 'Ансан (ANS)';
  return '—';
}

String? metalCategoryBadgeLabel(String? category) {
  final raw = category?.trim().toLowerCase() ?? '';
  if (raw.isEmpty) return null;
  if (raw == 'gold' || raw.contains('золот')) return 'Золото';
  if (raw == 'silver' || raw.contains('сереб')) return 'Серебро';
  return null;
}

String formatWeightGrams(double? grams) {
  if (grams == null || grams <= 0) return '';
  return '${grams.toStringAsFixed(2)} г';
}

class SalesHistoryScreen extends StatefulWidget {
  const SalesHistoryScreen({
    super.key,
    this.repository,
    this.onProductReturned,
  });

  final SalesHistoryRepository? repository;
  final VoidCallback? onProductReturned;

  @override
  State<SalesHistoryScreen> createState() => SalesHistoryScreenState();
}

class SalesHistoryScreenState extends State<SalesHistoryScreen> {
  late final SalesHistoryRepository _repo;
  final _scrollController = ScrollController();
  final _rows = <SalesHistoryRow>[];

  late DateTimeRange _selectedRange;
  SalesHistoryStoreFilter _storeFilter = SalesHistoryStoreFilter.all;
  final _sellerController = TextEditingController();
  Timer? _sellerDebounce;
  SalesHistorySummary? _summary;
  bool _kpiLoading = false;
  bool _listLoading = false;
  bool _loadingMore = false;
  bool _hasMore = true;
  int _pageIndex = 0;
  String? _error;
  String? _returnBusyKey;
  Set<String> _reversedLegacyIds = const {};
  List<SalesRowGroupMeta> _groupMeta = const [];

  String get _rangeStartIso => _isoDateKst(_selectedRange.start);
  String get _rangeEndIso => _isoDateKst(_selectedRange.end);

  @override
  void initState() {
    super.initState();
    _repo = widget.repository ?? SalesHistoryRepository();
    _selectedRange = defaultSalesHistoryRangeKst();
    _scrollController.addListener(_onScroll);
    _loadInitial();
  }

  @override
  void dispose() {
    _sellerDebounce?.cancel();
    _sellerController.dispose();
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void reload() {
    if (!mounted) return;
    _loadInitial();
  }

  void _recomputeReversalIndex() {
    _reversedLegacyIds = SalesHistoryRow.collectReversedLegacyIds(_rows);
    _groupMeta = computeSalesHistoryGroupMeta(_rows);
  }

  bool _canShowReturnButton(SalesHistoryRow row) {
    if (!row.canProcessPosReturn) return false;
    if (_reversedLegacyIds.contains(row.legacyId)) return false;
    return true;
  }

  List<SalesHistoryRow> _mergeAndStripLayawayDuplicates(
    Iterable<SalesHistoryRow> incoming,
  ) {
    final combined = [..._rows, ...incoming];
    final hidden = SalesHistoryRow.layawayBuyoutMirroredSaleLegacyIds(combined);
    if (hidden.isEmpty) return combined;
    return combined.where((r) => !hidden.contains(r.legacyId)).toList();
  }

  List<SalesHistoryRow> _filterRowsBySeller(List<SalesHistoryRow> rows) {
    final query = _sellerController.text.trim().toUpperCase();
    if (query.isEmpty) return rows;
    return rows.where((row) {
      final name = row.sellerName?.trim().toUpperCase() ?? '';
      final code = row.sellerCode?.trim().toUpperCase() ?? '';
      if (name.contains(query) || code.contains(query)) return true;
      if (row.isScrapIntake) {
        final summary = row.scrapIntakeSummary?.trim().toUpperCase() ?? '';
        final notes = row.scrapIntakeNotes?.trim().toUpperCase() ?? '';
        final sku = row.sku.trim().toUpperCase();
        final title = row.productName?.trim().toUpperCase() ?? '';
        if (summary.contains(query) ||
            notes.contains(query) ||
            sku.contains(query) ||
            title.contains(query)) {
          return true;
        }
      } else if (row.isReservationPayment) {
        final customer = row.reservationCustomerName?.trim().toUpperCase() ?? '';
        final phone = row.reservationCustomerPhone?.trim().toUpperCase() ?? '';
        final sku = row.sku.trim().toUpperCase();
        final items = row.reservationItemsSummary?.trim().toUpperCase() ?? '';
        if (customer.contains(query) ||
            phone.contains(query) ||
            sku.contains(query) ||
            items.contains(query)) {
          return true;
        }
      } else {
        final sku = row.sku.trim().toUpperCase();
        final title = row.productName?.trim().toUpperCase() ?? '';
        if (sku.contains(query) || title.contains(query)) return true;
      }
      return false;
    }).toList();
  }

  bool _showReturnedBadge(SalesHistoryRow row) {
    return row.isPwaSale &&
        !row.isReturnLine &&
        _reversedLegacyIds.contains(row.legacyId);
  }

  Future<void> _loadInitial() async {
    setState(() {
      _listLoading = true;
      _kpiLoading = true;
      _error = null;
      _rows.clear();
      _pageIndex = 0;
      _hasMore = true;
      _reversedLegacyIds = const {};
      _groupMeta = const [];
      _summary = null;
    });

    try {
      final store = _storeFilter.rpcValue;
      final summary = await _repo.fetchSummary(
        soldDateKstStart: _rangeStartIso,
        soldDateKstEnd: _rangeEndIso,
        store: store,
        sellerName: _sellerController.text,
      );
      final page = await _repo.fetchPage(
        pageIndex: 0,
        soldDateKstStart: _rangeStartIso,
        soldDateKstEnd: _rangeEndIso,
        store: store,
      );
      _rows
        ..clear()
        ..addAll(_mergeAndStripLayawayDuplicates(_filterRowsBySeller(page)));
      _recomputeReversalIndex();
      if (!mounted) return;
      setState(() {
        _summary = summary;
        _hasMore = page.length >= SalesHistoryRepository.defaultPageSize;
        _pageIndex = 1;
        _listLoading = false;
        _kpiLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _listLoading = false;
        _kpiLoading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || !_hasMore || _listLoading) return;
    setState(() => _loadingMore = true);
    try {
      final page = await _repo.fetchPage(
        pageIndex: _pageIndex,
        soldDateKstStart: _rangeStartIso,
        soldDateKstEnd: _rangeEndIso,
        store: _storeFilter.rpcValue,
      );
      final merged =
          _mergeAndStripLayawayDuplicates(_filterRowsBySeller(page));
      _rows
        ..clear()
        ..addAll(merged);
      _recomputeReversalIndex();
      if (!mounted) return;
      setState(() {
        _hasMore = page.length >= SalesHistoryRepository.defaultPageSize;
        _pageIndex += 1;
        _loadingMore = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadingMore = false;
        _error = error.toString();
      });
    }
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.maxScrollExtent <= 0) return;
    if (pos.pixels >= pos.maxScrollExtent - 280) {
      _loadMore();
    }
  }

  Future<void> _pickDateRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2024),
      lastDate: DateTime.now().add(const Duration(days: 1)),
      initialDateRange: _selectedRange,
      locale: const Locale('ru', 'RU'),
      helpText: 'Период продаж (KST)',
    );
    if (picked == null || !mounted) return;
    setState(() => _selectedRange = picked);
    await _loadInitial();
  }

  void _onSellerChanged(String _) {
    _sellerDebounce?.cancel();
    _sellerDebounce = Timer(const Duration(milliseconds: 400), _loadInitial);
  }

  void _onStoreChanged(SalesHistoryStoreFilter next) {
    if (next.rpcValue == _storeFilter.rpcValue) return;
    setState(() => _storeFilter = next);
    _loadInitial();
  }

  void _snack(String message, {bool error = false}) {
    showAdminToast(context, message, error: error);
  }

  Future<void> _openPosReturnDialog(SalesHistoryRow row) async {
    if (!_canShowReturnButton(row)) {
      _snack('Возврат недоступен для этой продажи', error: true);
      return;
    }

    final productId = row.resolvedProductId;
    if (productId == null || productId.isEmpty) {
      _snack('Не найден product_id для возврата', error: true);
      return;
    }

    final result = await showDialog<_PosReturnFormData>(
      context: context,
      builder: (context) => _PosReturnDialog(
        sku: row.sku,
        productId: productId,
      ),
    );
    if (result == null || !mounted) return;

    setState(() => _returnBusyKey = row.legacyId);
    try {
      await _repo.processPosProductReturn(
        productId: productId,
        reason: result.reason,
        adminName: result.adminName,
      );
      if (!mounted) return;
      setState(() => _returnBusyKey = null);
      _snack('Товар успешно возвращен на витрину!');
      widget.onProductReturned?.call();
      await _loadInitial();
    } catch (error) {
      if (!mounted) return;
      setState(() => _returnBusyKey = null);
      final message = error is StateError
          ? error.message
          : error.toString().replaceFirst('Exception: ', '');
      _snack(message, error: true);
    }
  }

  Future<void> _openPhotoPreview(SalesHistoryRow row) async {
    final urls = row.isScrapIntake && row.scrapIntakePhotoUrls.isNotEmpty
        ? row.scrapIntakePhotoUrls
        : [
            if (row.imageUrl != null && row.imageUrl!.trim().isNotEmpty)
              row.imageUrl!.trim(),
          ];
    if (urls.isEmpty) {
      if (row.isScrapIntake) _openScrapIntakeDetails(row);
      return;
    }
    final title = row.sku.isNotEmpty ? row.sku : row.productName ?? 'Фото';
    await showAdminProductPhotoPreview(
      context,
      title: title,
      subtitle: row.historySecondaryLine ?? row.productName,
      imageUrls: urls,
    );
  }

  void _openScrapIntakeDetails(SalesHistoryRow row) {
    if (!row.isScrapIntake) return;
    final photoUrls = row.scrapIntakePhotoUrls;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardBackground,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text('Приёмка лома', style: AppTypography.heading(fontSize: 18)),
                const SizedBox(height: 6),
                Text(
                  row.sku.isNotEmpty ? row.sku : '—',
                  style: AppTypography.productMeta(),
                ),
                const SizedBox(height: 12),
                _ScrapDetailLine(
                  label: 'Дата (KST)',
                  value: formatSoldAtKst(row),
                ),
                _ScrapDetailLine(
                  label: 'Филиал',
                  value: salesStorePointLabel(row.storeLocation),
                ),
                _ScrapDetailLine(
                  label: 'Принял',
                  value: row.sellerName?.trim().isNotEmpty == true
                      ? row.sellerName!
                      : '—',
                ),
                if (row.scrapIntakeSummary != null &&
                    row.scrapIntakeSummary!.trim().isNotEmpty)
                  _ScrapDetailLine(
                    label: 'Состав',
                    value: row.scrapIntakeSummary!,
                  ),
                if (row.scrapIntakeNotes != null &&
                    row.scrapIntakeNotes!.trim().isNotEmpty)
                  _ScrapDetailLine(
                    label: 'Клиент / комментарий',
                    value: row.scrapIntakeNotes!,
                  ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Выплата из кассы',
                      style: AppTypography.productMeta().copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    KrwText(
                      amount: row.priceKrw,
                      style: AppTypography.price(fontSize: 18).copyWith(
                        color: AppColors.saleRed,
                      ),
                      digitStyle: AppTypography.price(fontSize: 18).copyWith(
                        color: AppColors.saleRed,
                      ),
                    ),
                  ],
                ),
                if (photoUrls.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      showAdminProductPhotoPreview(
                        context,
                        title: row.sku,
                        subtitle: row.scrapIntakeSummary,
                        imageUrls: photoUrls,
                      );
                    },
                    icon: const Icon(Icons.photo_library_outlined, size: 18),
                    label: Text('Фото (${photoUrls.length})'),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget? _buildSalesRowTile(int index) {
    if (index >= _rows.length) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    final row = _rows[index];
    final meta =
        index < _groupMeta.length ? _groupMeta[index] : SalesRowGroupMeta.solo;
    final prevMeta =
        index > 0 && index - 1 < _groupMeta.length ? _groupMeta[index - 1] : null;
    final nextMeta =
        index + 1 < _groupMeta.length ? _groupMeta[index + 1] : null;
    final sameGroupAsPrev = prevMeta != null &&
        meta.isMultiItemGroup &&
        prevMeta.groupKey == meta.groupKey;
    final sameGroupAsNext = nextMeta != null &&
        meta.isMultiItemGroup &&
        nextMeta.groupKey == meta.groupKey;
    return _SalesHistoryTile(
      row: row,
      groupMeta: meta,
      tilePadding: EdgeInsets.only(
        top: sameGroupAsPrev ? 4 : 0,
        bottom: sameGroupAsNext ? 4 : 10,
      ),
      returnBusy: _returnBusyKey == row.legacyId,
      showReturnedBadge: _showReturnedBadge(row),
      onPhotoTap: () => _openPhotoPreview(row),
      onDetailsTap:
          row.isScrapIntake ? () => _openScrapIntakeDetails(row) : null,
      onReturn: _canShowReturnButton(row)
          ? () => _openPosReturnDialog(row)
          : null,
    );
  }

  Widget _buildKpiHeader() => _KpiHeader(
        rangeLabel: formatSalesRangeLabel(_selectedRange),
        storeFilter: _storeFilter,
        sellerController: _sellerController,
        summary: _summary,
        loading: _kpiLoading,
        onPickRange: _pickDateRange,
        onStoreChanged: _onStoreChanged,
        onSellerChanged: _onSellerChanged,
      );

  @override
  Widget build(BuildContext context) {
    final mobileScroll = MediaQuery.sizeOf(context).width < 700;

    if (mobileScroll) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: RefreshIndicator(
          onRefresh: _loadInitial,
          child: CustomScrollView(
            controller: _scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(child: _buildKpiHeader()),
              if (_error != null)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: Text(
                      _error!,
                      style: AppTypography.productMeta()
                          .copyWith(color: AppColors.saleRed),
                    ),
                  ),
                ),
              if (_listLoading && _rows.isEmpty)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: CircularProgressIndicator()),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) =>
                          _buildSalesRowTile(index) ?? const SizedBox.shrink(),
                      childCount: _rows.length + (_hasMore ? 1 : 0),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildKpiHeader(),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Text(
                _error!,
                style: AppTypography.productMeta().copyWith(color: AppColors.saleRed),
              ),
            ),
          Expanded(
            child: _listLoading && _rows.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: _loadInitial,
                    child: ListView.builder(
                      controller: _scrollController,
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                      itemCount: _rows.length + (_hasMore ? 1 : 0),
                      itemBuilder: (context, index) =>
                          _buildSalesRowTile(index) ?? const SizedBox.shrink(),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

int _drawerKrw(SalesHistorySummary? summary) {
  if (summary == null) return 0;
  if (summary.hasShiftCash) return summary.shiftCashKrw;
  if (summary.tradeInScrapKrw > 0 ||
      summary.standaloneScrapPayoutKrw > 0 ||
      summary.reservationsNetKrw != 0) {
    return summary.netCashKrw;
  }
  return summary.totalSumKrw;
}

List<String> _methodOrder(Map<String, int> methods) {
  const preferred = ['cash', 'card', 'transfer', 'unknown'];
  final rest = methods.keys.where((key) => !preferred.contains(key)).toList()
    ..sort();
  return [...preferred.where(methods.containsKey), ...rest];
}

String _methodLabel(String method) {
  if (method == 'unknown') return 'Прочее';
  return AdminPosPaymentMethods.label(method);
}

class _ShiftCashBreakdown extends StatelessWidget {
  const _ShiftCashBreakdown({required this.summary});

  final SalesHistorySummary? summary;

  TextStyle get _labelStyle => AppTypography.productMeta().copyWith(
        color: AppColors.textOnPrimary.withValues(alpha: 0.92),
        fontSize: 12,
      );

  TextStyle get _valueStyle => AppTypography.productMeta().copyWith(
        color: AppColors.textOnPrimary,
        fontSize: 12,
        fontWeight: FontWeight.w600,
      );

  TextStyle get _finalLabelStyle => AppTypography.productMeta().copyWith(
        color: AppColors.textOnPrimary,
        fontSize: 13,
        fontWeight: FontWeight.w700,
      );

  TextStyle get _finalValueStyle => AppTypography.heading(fontSize: 18).copyWith(
        color: AppColors.textOnPrimary,
      );

  Widget _line({
    required String label,
    required int amountKrw,
    String? suffix,
    bool showPlusSign = false,
    Color? valueTint,
    bool bold = false,
  }) {
    final valueColor = valueTint ?? AppColors.textOnPrimary;
    final amtStyle = (bold ? _finalValueStyle : _valueStyle).copyWith(
      color: valueColor,
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Expanded(
            child: Text(
              '$label${suffix ?? ''}',
              style: bold
                  ? _finalLabelStyle
                  : _labelStyle.copyWith(
                      color: valueTint != null
                          ? valueTint.withValues(alpha: 0.95)
                          : _labelStyle.color,
                    ),
            ),
          ),
          KrwText(
            amount: amountKrw,
            showPlusSign: showPlusSign,
            style: amtStyle,
            digitStyle: amtStyle,
            currencyColor: valueColor,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = summary;
    if (s == null) return const SizedBox.shrink();

    final gross = s.grossSalesKrw > 0 ? s.grossSalesKrw : s.totalSumKrw;
    final reservations = s.reservationsNetKrw != 0
        ? s.reservationsNetKrw
        : s.reservationCashKrw;
    final returns = s.returnsSumKrw;
    final shiftTotal = s.hasShiftCash ? s.shiftCashKrw : _drawerKrw(s);

    final cash = s.cashKrw != 0 ? s.cashKrw : (s.byMethod['cash'] ?? 0);
    final card = s.cardKrw != 0 ? s.cardKrw : (s.byMethod['card'] ?? 0);
    final transfer =
        s.transferKrw != 0 ? s.transferKrw : (s.byMethod['transfer'] ?? 0);
    final showMethods = cash != 0 || card != 0 || transfer != 0 ||
        s.byMethod.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _line(
          label: 'Общая сумма продаж:',
          amountKrw: gross,
          suffix: ' (${s.totalCount} поз.)',
        ),
        if (s.tradeInScrapKrw > 0)
          _line(
            label: 'С учётом лома (Trade-In):',
            amountKrw: -s.tradeInScrapKrw,
          ),
        if (s.standaloneScrapPayoutKrw > 0)
          _line(
            label: 'Выкуп лома (приёмка):',
            amountKrw: -s.standaloneScrapPayoutKrw,
            suffix: s.standaloneScrapCount > 0
                ? ' (${s.standaloneScrapCount} акт.)'
                : null,
            valueTint: const Color(0xFFFFE0B2),
          ),
        if (reservations != 0)
          _line(
            label: 'Залоги и доплаты:',
            amountKrw: reservations,
            showPlusSign: reservations > 0,
          ),
        if (returns > 0)
          _line(
            label: 'Возвраты:',
            amountKrw: -returns,
            suffix: s.returnsCount > 0 ? ' (${s.returnsCount} поз.)' : null,
            valueTint: const Color(0xFFFFE0B2),
          ),
        const SizedBox(height: 4),
        _line(
          label: 'Итоговая в кассе:',
          amountKrw: shiftTotal,
          bold: true,
        ),
        if (showMethods) ...[
          const SizedBox(height: 10),
          if (cash != 0)
            _line(label: 'Наличные:', amountKrw: cash),
          if (card != 0) _line(label: 'Карта:', amountKrw: card),
          if (transfer != 0) _line(label: 'Перевод:', amountKrw: transfer),
          for (final method in _methodOrder(s.byMethod))
            if (method != 'cash' &&
                method != 'card' &&
                method != 'transfer' &&
                (s.byMethod[method] ?? 0) != 0)
              _line(
                label: '${_methodLabel(method)}:',
                amountKrw: s.byMethod[method] ?? 0,
              ),
        ],
      ],
    );
  }
}

class _KpiHeader extends StatelessWidget {
  const _KpiHeader({
    required this.rangeLabel,
    required this.storeFilter,
    required this.sellerController,
    required this.summary,
    required this.loading,
    required this.onPickRange,
    required this.onStoreChanged,
    required this.onSellerChanged,
  });

  final String rangeLabel;
  final SalesHistoryStoreFilter storeFilter;
  final TextEditingController sellerController;
  final SalesHistorySummary? summary;
  final bool loading;
  final VoidCallback onPickRange;
  final void Function(SalesHistoryStoreFilter) onStoreChanged;
  final ValueChanged<String> onSellerChanged;

  @override
  Widget build(BuildContext context) {
    final s = summary;
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.primary.withValues(alpha: 0.92),
            AppColors.accent.withValues(alpha: 0.85),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.18),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed: onPickRange,
                icon: const Icon(Icons.date_range_outlined, size: 18),
                label: Text(
                  rangeLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.textOnPrimary,
                  side: BorderSide(color: AppColors.textOnPrimary.withValues(alpha: 0.6)),
                ),
              ),
              _StoreSegmentedControl(
                selected: storeFilter,
                onChanged: onStoreChanged,
              ),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.sizeOf(context).width - 72,
                  minWidth: 160,
                ),
                child: TextField(
                  controller: sellerController,
                  onChanged: onSellerChanged,
                  cursorColor: const Color(0xFF111827),
                  style: const TextStyle(
                    color: Color(0xFF111827),
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                  decoration: InputDecoration(
                    isDense: true,
                    filled: true,
                    fillColor: Colors.white.withValues(alpha: 0.96),
                    hintText: 'Касса: продавец (имя или код)',
                    hintStyle: const TextStyle(
                      color: Color(0xFF6B7280),
                      fontSize: 13,
                    ),
                    prefixIcon: const Icon(
                      Icons.search,
                      color: Color(0xFF4B5563),
                      size: 20,
                    ),
                    suffixIcon: sellerController.text.trim().isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(
                              Icons.close,
                              color: Color(0xFF4B5563),
                              size: 20,
                            ),
                            tooltip: 'Очистить',
                            onPressed: () {
                              sellerController.clear();
                              onSellerChanged('');
                            },
                          ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(
                        color: Colors.white.withValues(alpha: 0.35),
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(
                        color: Color(0xFF2563EB),
                        width: 1.5,
                      ),
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'Отчёт за период (KST)',
            style: AppTypography.caption(
              color: AppColors.textOnPrimary,
              fontWeight: FontWeight.w600,
            ).copyWith(fontSize: 14),
          ),
          const SizedBox(height: 8),
          if (loading)
            const SizedBox(
              height: 80,
              child: Align(
                alignment: Alignment.centerLeft,
                child: SizedBox(
                  width: 28,
                  height: 28,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                ),
              ),
            )
          else ...[
            KrwText(
              amount: _drawerKrw(s),
              style: AppTypography.heading(fontSize: 30).copyWith(
                color: AppColors.textOnPrimary,
                letterSpacing: -0.5,
              ),
              digitStyle: AppTypography.heading(fontSize: 30).copyWith(
                color: AppColors.textOnPrimary,
                letterSpacing: -0.5,
              ),
              currencyColor: AppColors.textOnPrimary,
            ),
            const SizedBox(height: 6),
            Text(
              'Итого в кассе',
              style: AppTypography.productMeta().copyWith(
                color: AppColors.textOnPrimary.withValues(alpha: 0.88),
                fontSize: 11,
              ),
            ),
            const SizedBox(height: 12),
            _ShiftCashBreakdown(summary: s),
            if (sellerController.text.trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'Касса отфильтрована по продавцу. Список продаж и металл — по всем.',
                  style: AppTypography.productMeta().copyWith(
                    color: AppColors.textOnPrimary.withValues(alpha: 0.8),
                    fontSize: 11,
                  ),
                ),
              ),
            const SizedBox(height: 14),
            _MetalKpiLine(
              title: 'Золото',
              weightGrams: s?.goldWeightGrams ?? 0,
              sumKrw: s?.goldSumKrw ?? 0,
              count: s?.goldCount ?? 0,
            ),
            const SizedBox(height: 8),
            _MetalKpiLine(
              title: 'Серебро',
              weightGrams: s?.silverWeightGrams ?? 0,
              sumKrw: s?.silverSumKrw ?? 0,
              count: s?.silverCount ?? 0,
            ),
            if ((s?.otherCount ?? 0) > 0) ...[
              const SizedBox(height: 8),
              Text(
                'Прочее: ${s!.otherCount} поз.',
                style: AppTypography.productMeta().copyWith(
                  color: AppColors.textOnPrimary.withValues(alpha: 0.85),
                  fontSize: 12,
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _StoreSegmentedControl extends StatelessWidget {
  const _StoreSegmentedControl({
    required this.selected,
    required this.onChanged,
  });

  final SalesHistoryStoreFilter selected;
  final void Function(SalesHistoryStoreFilter) onChanged;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<String>(
      segments: const [
        ButtonSegment(value: 'ALL', label: Text('Все')),
        ButtonSegment(value: 'ICN', label: Text('Инчхон (ICN)')),
        ButtonSegment(value: 'ANS', label: Text('Ансан (ANS)')),
      ],
      selected: {selected.rpcValue},
      onSelectionChanged: (set) {
        final value = set.first;
        for (final filter in SalesHistoryStoreFilter.values) {
          if (filter.rpcValue == value) {
            onChanged(filter);
            return;
          }
        }
      },
      style: ButtonStyle(
        visualDensity: VisualDensity.compact,
        foregroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return AppColors.primary;
          }
          return AppColors.textOnPrimary;
        }),
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return AppColors.textOnPrimary;
          }
          return AppColors.textOnPrimary.withValues(alpha: 0.12);
        }),
        side: WidgetStateProperty.all(
          BorderSide(color: AppColors.textOnPrimary.withValues(alpha: 0.45)),
        ),
      ),
    );
  }
}

class _MetalKpiLine extends StatelessWidget {
  const _MetalKpiLine({
    required this.title,
    required this.weightGrams,
    required this.sumKrw,
    required this.count,
  });

  final String title;
  final double weightGrams;
  final int sumKrw;
  final int count;

  @override
  Widget build(BuildContext context) {
    final weightText =
        weightGrams > 0 ? '${weightGrams.toStringAsFixed(2)} г · ' : '';
    return Text(
      '$title: $weightText${formatWon(sumKrw)} · $count шт.',
      style: AppTypography.productMeta().copyWith(
        color: AppColors.textOnPrimary.withValues(alpha: 0.92),
        fontWeight: FontWeight.w500,
      ),
    );
  }
}

class _SaleBatchGroupPalette {
  const _SaleBatchGroupPalette({
    required this.background,
    required this.border,
    required this.accent,
  });

  final Color background;
  final Color border;
  final Color accent;

  static const palettes = <_SaleBatchGroupPalette>[
    _SaleBatchGroupPalette(
      background: Color(0xFFFFFBEB),
      border: Color(0xFFFDE68A),
      accent: Color(0xFFF59E0B),
    ),
    _SaleBatchGroupPalette(
      background: Color(0xFFF0F9FF),
      border: Color(0xFFBAE6FD),
      accent: Color(0xFF38BDF8),
    ),
    _SaleBatchGroupPalette(
      background: Color(0xFFF0FDF4),
      border: Color(0xFFBBF7D0),
      accent: Color(0xFF4ADE80),
    ),
  ];
}

class _SalesHistoryTile extends StatelessWidget {
  const _SalesHistoryTile({
    required this.row,
    required this.groupMeta,
    required this.onPhotoTap,
    this.tilePadding = const EdgeInsets.only(bottom: 10),
    this.onReturn,
    this.onDetailsTap,
    this.returnBusy = false,
    this.showReturnedBadge = false,
  });

  final SalesHistoryRow row;
  final SalesRowGroupMeta groupMeta;
  final EdgeInsets tilePadding;
  final VoidCallback onPhotoTap;
  final VoidCallback? onReturn;
  final VoidCallback? onDetailsTap;
  final bool returnBusy;
  final bool showReturnedBadge;

  @override
  Widget build(BuildContext context) {
    final primaryTitle = row.historyPrimaryTitle;
    final secondaryLine = row.historySecondaryLine;
    final weightText = row.isReservationPayment || row.isScrapIntake
        ? ''
        : formatWeightGrams(row.weightGrams);
    final metal = metalCategoryBadgeLabel(row.metalCategory);
    final payment = row.paymentMethod?.trim();
    final paymentLabel = row.isScrapIntake
        ? 'Наличные (выкуп)'
        : payment != null && payment.isNotEmpty
            ? AdminPosPaymentMethods.label(payment)
            : '—';
    final seller = row.sellerName?.trim();
    final manufacturer = row.manufacturer?.trim();
    final soldAt = formatSoldAtKst(row);
    final showBatchCash = groupMeta.showBatchCashSummary;

    _SaleBatchGroupPalette? palette;
    if (groupMeta.isMultiItemGroup && groupMeta.groupColorIndex != null) {
      palette = _SaleBatchGroupPalette
          .palettes[groupMeta.groupColorIndex! % _SaleBatchGroupPalette.palettes.length];
    }
    final cardColor = palette?.background ?? AppColors.cardBackground;
    final borderColor = palette?.border ?? AppColors.border;
    final accentColor = palette?.accent;

    final tileBody = Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border(
              left: accentColor != null
                  ? BorderSide(color: accentColor, width: 4)
                  : BorderSide(color: borderColor),
              top: BorderSide(color: borderColor),
              right: BorderSide(color: borderColor),
              bottom: BorderSide(color: borderColor),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _SaleThumb(url: row.imageUrl, onTap: onPhotoTap),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      primaryTitle,
                      style: AppTypography.productName(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (secondaryLine != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        secondaryLine,
                        style: AppTypography.productMeta(),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        if (weightText.isNotEmpty)
                          _InfoChip(
                            icon: Icons.scale_outlined,
                            label: weightText,
                          ),
                        if (metal != null)
                          _InfoChip(
                            icon: Icons.diamond_outlined,
                            label: metal,
                            emphasized: true,
                          ),
                        _InfoChip(
                          icon: Icons.store_outlined,
                          label: salesStorePointLabel(row.storeLocation),
                        ),
                        if (manufacturer != null && manufacturer.isNotEmpty)
                          _InfoChip(
                            icon: Icons.factory_outlined,
                            label: manufacturer,
                          ),
                        _InfoChip(
                          icon: Icons.person_outline,
                          label: (seller != null && seller.isNotEmpty)
                              ? seller
                              : '—',
                        ),
                        _InfoChip(
                          icon: Icons.payments_outlined,
                          label: paymentLabel,
                        ),
                        _InfoChip(
                          icon: Icons.schedule,
                          label: soldAt,
                        ),
                        if (row.isScrapIntake)
                          _InfoChip(
                            icon: Icons.scale_outlined,
                            label: 'Приёмка лома',
                            emphasized: true,
                          ),
                        if (row.isTradeIn && row.scrapTradeInKrw > 0)
                          _InfoChip(
                            icon: Icons.recycling_outlined,
                            label: 'С ломом (Trade-In)',
                            emphasized: true,
                          ),
                        if (row.reservationPaymentKindBadge != null)
                          _InfoChip(
                            icon: Icons.bookmark_outline,
                            label: row.reservationPaymentKindBadge!,
                            emphasized: true,
                          ),
                        if (row.reservationLifecycleBadge != null)
                          _InfoChip(
                            icon: Icons.event_available_outlined,
                            label: row.reservationLifecycleBadge!,
                          ),
                      ],
                    ),
                    if (showBatchCash &&
                        row.isTradeIn &&
                        row.scrapTradeInKrw > 0) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Лом: ${formatWon(-row.scrapTradeInKrw)}',
                        style: AppTypography.productMeta().copyWith(
                          color: AppColors.saleRed,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (row.netCashDeltaKrw != null)
                        Text(
                          row.netCashDeltaKrw! > 0
                              ? 'Получено от клиента: ${formatWonDelta(row.netCashDeltaKrw!)}'
                              : row.netCashDeltaKrw! < 0
                                  ? 'Доплачено покупателю: ${formatWon(-row.netCashDeltaKrw!.abs())}'
                                  : 'Обмен без доплаты',
                          style: AppTypography.productMeta(),
                        ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _SalePriceColumn(
                row: row,
                showNetCashSummary: showBatchCash,
                onReturn: onReturn,
                returnBusy: returnBusy,
                showReturnedBadge: showReturnedBadge,
              ),
            ],
          ),
        );

    final wrapped = onDetailsTap != null
        ? InkWell(
            onTap: onDetailsTap,
            borderRadius: BorderRadius.circular(12),
            child: tileBody,
          )
        : tileBody;

    return Padding(
      padding: tilePadding,
      child: Material(
        color: row.isScrapIntake
            ? AppColors.saleRed.withValues(alpha: 0.04)
            : cardColor,
        borderRadius: BorderRadius.circular(12),
        child: wrapped,
      ),
    );
  }
}

class _ScrapDetailLine extends StatelessWidget {
  const _ScrapDetailLine({required this.label, required this.value});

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
            width: 132,
            child: Text(
              label,
              style: AppTypography.productMeta().copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Text(value, style: AppTypography.productMeta()),
          ),
        ],
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({
    required this.icon,
    required this.label,
    this.emphasized = false,
  });

  final IconData icon;
  final String label;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final bg = emphasized
        ? AppColors.accent.withValues(alpha: 0.12)
        : AppColors.background;
    final fg = emphasized ? AppColors.accent : AppColors.textSecondary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.8)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: fg),
          const SizedBox(width: 4),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 200),
            child: Text(
              label,
              style: AppTypography.productMeta().copyWith(
                fontSize: 11,
                color: fg,
                fontWeight: emphasized ? FontWeight.w600 : FontWeight.w400,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

class _SalePriceColumn extends StatelessWidget {
  const _SalePriceColumn({
    required this.row,
    this.showNetCashSummary = true,
    this.onReturn,
    this.returnBusy = false,
    this.showReturnedBadge = false,
  });

  final SalesHistoryRow row;
  final bool showNetCashSummary;
  final VoidCallback? onReturn;
  final bool returnBusy;
  final bool showReturnedBadge;

  @override
  Widget build(BuildContext context) {
    final cashOut = row.isStandaloneScrapCashOut || row.isReturnLine;
    final showsDiscount = row.showsDiscount;
    final discountPct = row.discountPercent > 0
        ? row.discountPercent
        : (row.listPriceKrw != null && row.listPriceKrw! > row.priceKrw
            ? (((row.listPriceKrw! - row.priceKrw) / row.listPriceKrw!) * 100)
                .round()
            : 0);

    return SizedBox(
      width: 118,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (showsDiscount) ...[
            KrwText(
              amount: row.displayListPriceKrw,
              style: AppTypography.productMeta().copyWith(
                color: AppColors.textSecondary,
                fontSize: 12,
              ),
              digitStyle: AppTypography.productMeta().copyWith(
                color: AppColors.textSecondary,
                fontSize: 12,
              ),
              decoration: TextDecoration.lineThrough,
              decorationColor: AppColors.textSecondary,
            ),
            if (discountPct > 0)
              Container(
                margin: const EdgeInsets.only(top: 2, bottom: 2),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.saleRed.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '-$discountPct%',
                  style: AppTypography.productMeta().copyWith(
                    fontSize: 11,
                    color: AppColors.saleRed,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
          KrwText(
            amount: row.priceKrw,
            showPlusSign: row.isReservationPayment && row.priceKrw > 0,
            currencyColor: row.isReservationPayment && !row.isReturnLine
                ? AppColors.currencyWonAccent
                : null,
            style: AppTypography.price(fontSize: 17).copyWith(
              color: cashOut ? AppColors.saleRed : null,
            ),
            digitStyle: AppTypography.price(fontSize: 17).copyWith(
              color: cashOut ? AppColors.saleRed : null,
            ),
            textAlign: TextAlign.end,
          ),
          if (row.isTradeIn &&
              row.scrapTradeInKrw > 0 &&
              row.netCashDeltaKrw != null) ...[
            const SizedBox(height: 4),
            if (showNetCashSummary)
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: KrwText(
                  amount: row.netCashDeltaKrw!,
                  showPlusSign: row.netCashDeltaKrw! > 0,
                  currencyColor: AppColors.currencyWonAccent,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.saleRed,
                  ),
                  digitStyle: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.saleRed,
                  ),
                  textAlign: TextAlign.end,
                ),
              )
            else
              SizedBox(
                height: 22,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    '—',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                      height: 1.2,
                    ),
                  ),
                ),
              ),
          ],
          if (showReturnedBadge) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.textSecondary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                'Возвращено',
                style: AppTypography.productMeta().copyWith(
                  fontSize: 11,
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
          if (onReturn != null) ...[
            const SizedBox(height: 6),
            SizedBox(
              height: 32,
              child: returnBusy
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : TextButton(
                      onPressed: onReturn,
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(
                        'Возврат',
                        style: AppTypography.productMeta().copyWith(
                          color: AppColors.accent,
                          fontWeight: FontWeight.w600,
                          fontSize: 11,
                        ),
                      ),
                    ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PosReturnFormData {
  const _PosReturnFormData({required this.reason, required this.adminName});

  final String reason;
  final String adminName;
}

class _PosReturnDialog extends StatefulWidget {
  const _PosReturnDialog({
    required this.sku,
    required this.productId,
  });

  final String sku;
  final String productId;

  @override
  State<_PosReturnDialog> createState() => _PosReturnDialogState();
}

class _PosReturnDialogState extends State<_PosReturnDialog> {
  final _reasonController = TextEditingController();
  final _adminController = TextEditingController(text: 'Администратор');
  String? _error;

  static const _reasonPresets = [
    'Передумал',
    'Брак',
    'Размер не подошёл',
  ];

  @override
  void dispose() {
    _reasonController.dispose();
    _adminController.dispose();
    super.dispose();
  }

  void _submit() {
    final reason = _reasonController.text.trim();
    final admin = _adminController.text.trim();
    if (reason.isEmpty || admin.isEmpty) {
      setState(() => _error = 'Заполните причину и имя администратора');
      return;
    }
    Navigator.pop(
      context,
      _PosReturnFormData(reason: reason, adminName: admin),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        'Возврат товара',
        style: AppTypography.heading(fontSize: 20),
      ),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'SKU ${widget.sku}',
                style: AppTypography.productName(),
              ),
              const SizedBox(height: 4),
              Text(
                'ID ${widget.productId}',
                style: AppTypography.productMeta(),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _reasonController,
                decoration: const InputDecoration(
                  labelText: 'Причина возврата',
                  hintText: 'Например: Передумал',
                  border: OutlineInputBorder(),
                ),
                textCapitalization: TextCapitalization.sentences,
                maxLines: 2,
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: _reasonPresets.map((preset) {
                  return ActionChip(
                    label: Text(preset),
                    onPressed: () {
                      _reasonController.text = preset;
                      setState(() => _error = null);
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _adminController,
                decoration: const InputDecoration(
                  labelText: 'Администратор / кассир',
                  border: OutlineInputBorder(),
                ),
                textCapitalization: TextCapitalization.words,
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  style: AppTypography.productMeta().copyWith(
                    color: AppColors.saleRed,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Отмена'),
        ),
        FilledButton.icon(
          onPressed: _submit,
          icon: const Icon(Icons.assignment_return_outlined),
          label: const Text('Оформить возврат'),
        ),
      ],
    );
  }
}

class _SaleThumb extends StatelessWidget {
  const _SaleThumb({this.url, required this.onTap});

  final String? url;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const size = 60.0;
    final hasUrl = url != null && url!.isNotEmpty;

    Widget child;
    if (!hasUrl) {
      child = Container(
        color: AppColors.background,
        alignment: Alignment.center,
        child: Icon(
          Icons.image_not_supported_outlined,
          color: AppColors.textSecondary.withValues(alpha: 0.5),
        ),
      );
    } else {
      child = Image.network(
        url!,
        fit: BoxFit.cover,
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return Container(
            color: AppColors.background,
            alignment: Alignment.center,
            child: const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          );
        },
        errorBuilder: (_, _, _) => Container(
          color: AppColors.background,
          alignment: Alignment.center,
          child: const Icon(Icons.broken_image_outlined, size: 22),
        ),
      );
    }

    return Material(
      color: AppColors.background,
      borderRadius: BorderRadius.circular(8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: hasUrl ? onTap : null,
        child: SizedBox(
          width: size,
          height: size,
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.border),
              borderRadius: BorderRadius.circular(8),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(7),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}