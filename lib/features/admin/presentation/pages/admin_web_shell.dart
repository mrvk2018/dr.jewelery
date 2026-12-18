import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/admin/admin_access.dart';
import '../../../../core/admin/admin_staff_session_store.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/seasonal_theme_controller.dart';
import '../../../../shared/models/google_play_installs_stats.dart';
import '../../../../shared/providers/profile_scope.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/services/database_service.dart';
import '../../../../screens/sales_history_screen.dart';
import '../screens/draft_intake_screen.dart';
import '../screens/product_transfers_screen.dart';
import '../screens/scrap_metal_intake_screen.dart';
import '../screens/staff_management_screen.dart';
import '../../../seller/presentation/screens/seller_my_payroll_screen.dart';
import '../../../seller/presentation/screens/seller_terminal_screen.dart';
import '../../application/inventory_active_session_counter.dart';
import '../../application/product_transfers_in_transit_counter.dart';
import '../widgets/admin_nav_count_badge.dart';
import '../../../../screens/inventory_revision_screen.dart';
import 'admin_bonus_management_screen.dart';
import 'admin_online_orders_screen.dart';
import '../widgets/batch_label_print_dialog.dart';
import '../../../seller/data/seller_shift_store_session.dart';
import '../../../seller/presentation/widgets/seller_shift_store_dialog.dart';
import 'jewelry_admin_dashboard.dart';

/// Web-админка: супер-админ или режим продавца (смена после пасхалки).
class AdminWebShell extends StatefulWidget {
  const AdminWebShell({super.key});

  @override
  State<AdminWebShell> createState() => _AdminWebShellState();
}

class _AdminWebShellState extends State<AdminWebShell> {
  static const _salesHistoryTabIndex = 3;
  static const _sellerSalesHistoryTabIndex = 3;
  static const _revisionNavLabel = 'Ревизия';
  static const _onlineOrdersNavLabel = 'Онлайн-заказы';
  static const _bonusManagementNavLabel = 'Управление бонусами';
  static const _scrapIntakeNavLabel = 'Приёмка лома';
  static const _wideNavBreakpoint = 900.0;

  final _scaffoldKey = GlobalKey<ScaffoldState>();
  int _selectedIndex = 0;
  final _dashboardKey = GlobalKey<JewelryAdminDashboardState>();
  final _salesHistoryKey = GlobalKey<SalesHistoryScreenState>();
  final _onlineOrdersKey = GlobalKey<AdminOnlineOrdersScreenState>();
  late final DatabaseService _database = DatabaseService.create();
  int _unpackedOnlineOrdersCount = 0;
  int _pendingScrapIntakeCount = 0;
  GooglePlayInstallsStats _googlePlayInstallsStats = GooglePlayInstallsStats.empty;
  late final ProductTransfersInTransitCounter _transfersInTransitCounter;
  late final InventoryActiveSessionCounter _inventoryActiveCounter;

  AdminStaffSession? _staffSession;
  bool _sessionReady = false;

  @override
  void initState() {
    super.initState();
    _transfersInTransitCounter = ProductTransfersInTransitCounter(_database);
    _transfersInTransitCounter.start();
    _inventoryActiveCounter = InventoryActiveSessionCounter(_database);
    _inventoryActiveCounter.start();
    _loadStaffSession();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_refreshOnlineOrdersBadge());
      unawaited(_refreshScrapIntakeBadge());
    });
  }

  Future<void> _refreshScrapIntakeBadge() async {
    try {
      final count = await _database.countPendingScrapIntakeTransfers();
      if (mounted) setState(() => _pendingScrapIntakeCount = count);
    } catch (_) {}
  }

  Future<void> _refreshOnlineOrdersBadge() async {
    try {
      final count = await _database.countUnpackedOnlineOrdersForStaff();
      if (mounted) setState(() => _unpackedOnlineOrdersCount = count);
    } catch (_) {}
  }

  Future<void> _refreshGooglePlayInstallsStats() async {
    try {
      final stats = await _database.fetchGooglePlayInstallsStats();
      if (mounted) setState(() => _googlePlayInstallsStats = stats);
    } catch (_) {}
  }

  static String _formatGooglePlaySyncKst(DateTime? syncedAtUtc) {
    if (syncedAtUtc == null) return '';
    final kst = syncedAtUtc.toUtc().add(const Duration(hours: 9));
    final d = kst.day.toString().padLeft(2, '0');
    final m = kst.month.toString().padLeft(2, '0');
    final h = kst.hour.toString().padLeft(2, '0');
    final min = kst.minute.toString().padLeft(2, '0');
    return 'обн. $d.$m $h:$min KST';
  }

  String _packedByLabel(AdminStaffSession? session, bool isSuperAdmin) =>
      session?.name.trim().isNotEmpty == true
          ? session!.name.trim()
          : (isSuperAdmin ? 'Админ' : 'Сотрудник');

  @override
  void dispose() {
    _transfersInTransitCounter.dispose();
    _inventoryActiveCounter.dispose();
    super.dispose();
  }

  void _refreshTransfersBadge() {
    _transfersInTransitCounter.refresh();
  }

  Future<void> _loadStaffSession() async {
    final session = await AdminStaffSessionStore.readActiveSession();
    if (!mounted) return;
    setState(() {
      _staffSession = session;
      _sessionReady = true;
    });
  }

  bool _isSellerStaffMode(bool isSuperAdmin) =>
      !isSuperAdmin && _staffSession != null;

  static const _newYearThemeNavLabel = 'Новогодняя тема';

  List<({IconData icon, IconData selectedIcon, String label})> _adminDestinations(
    bool isSuperAdmin, {
    required bool newYearThemeEnabled,
  }) =>
      [
        (
          icon: Icons.dashboard_outlined,
          selectedIcon: Icons.dashboard,
          label: 'Рабочий стол',
        ),
        (
          icon: Icons.local_shipping_outlined,
          selectedIcon: Icons.local_shipping,
          label: 'Трансферы',
        ),
        (
          icon: Icons.fact_check_outlined,
          selectedIcon: Icons.fact_check,
          label: _revisionNavLabel,
        ),
        (
          icon: Icons.history_edu_outlined,
          selectedIcon: Icons.history_edu,
          label: 'История продаж',
        ),
        if (isSuperAdmin)
          (
            icon: Icons.shopping_bag_outlined,
            selectedIcon: Icons.shopping_bag,
            label: _onlineOrdersNavLabel,
          ),
        if (isSuperAdmin)
          (
            icon: Icons.badge_outlined,
            selectedIcon: Icons.badge,
            label: 'Управление персоналом',
          ),
        if (isSuperAdmin)
          (
            icon: Icons.loyalty_outlined,
            selectedIcon: Icons.loyalty,
            label: _bonusManagementNavLabel,
          ),
        if (isSuperAdmin)
          (
            icon: Icons.scale_outlined,
            selectedIcon: Icons.scale,
            label: _scrapIntakeNavLabel,
          ),
        if (isSuperAdmin)
          (
            icon: Icons.print_outlined,
            selectedIcon: Icons.print,
            label: _batchLabelPrintNavLabel,
          ),
        (
          icon: newYearThemeEnabled
              ? Icons.ac_unit
              : Icons.auto_awesome_outlined,
          selectedIcon: Icons.ac_unit,
          label: _newYearThemeNavLabel,
        ),
        (
          icon: Icons.logout_outlined,
          selectedIcon: Icons.logout,
          label: _exitAdminNavLabel,
        ),
      ];

  List<({IconData icon, IconData selectedIcon, String label})>
      _sellerDestinations() => [
            (
              icon: Icons.point_of_sale_outlined,
              selectedIcon: Icons.point_of_sale,
              label: 'Витрина / Касса',
            ),
            (
              icon: Icons.payments_outlined,
              selectedIcon: Icons.account_balance_wallet,
              label: 'Моя зарплата',
            ),
            (
              icon: Icons.scale_outlined,
              selectedIcon: Icons.scale,
              label: 'Приёмка лома',
            ),
            (
              icon: Icons.history_edu_outlined,
              selectedIcon: Icons.history_edu,
              label: 'История продаж',
            ),
            (
              icon: Icons.shopping_bag_outlined,
              selectedIcon: Icons.shopping_bag,
              label: _onlineOrdersNavLabel,
            ),
            (
              icon: Icons.local_shipping_outlined,
              selectedIcon: Icons.local_shipping,
              label: 'Трансферы',
            ),
            (
              icon: Icons.fact_check_outlined,
              selectedIcon: Icons.fact_check,
              label: _revisionNavLabel,
            ),
            (
              icon: Icons.move_to_inbox_outlined,
              selectedIcon: Icons.move_to_inbox,
              label: 'Черновики',
            ),
          ];

  String _title({
    required bool isSuperAdmin,
    required bool sellerMode,
    required int index,
    required int destCount,
  }) {
    final safe = index.clamp(0, destCount - 1);
    if (sellerMode) {
      return switch (safe) {
        0 => 'Касса · витрина',
        1 => 'Моя зарплата и продажи',
        2 => 'Приёмка и журнал лома',
        3 => 'История продаж · KST / KRW',
        4 => _onlineOrdersNavLabel,
        5 => 'Трансферы ICN ↔ ANS',
        6 => 'Ревизия витрин',
        7 => 'Приёмка черновиков',
        _ => 'Смена продавца',
      };
    }
    return switch (safe) {
      0 => 'Доктор Ювелирка · Рабочий стол',
      1 => 'Трансферы ICN ↔ ANS',
      2 => 'Ревизия витрин',
      3 => 'История продаж · KST / KRW',
      4 when isSuperAdmin => _onlineOrdersNavLabel,
      5 when isSuperAdmin => 'Управление персоналом',
      6 when isSuperAdmin => _bonusManagementNavLabel,
      7 when isSuperAdmin => _scrapIntakeNavLabel,
      _ => 'Доктор Ювелирка',
    };
  }

  void _scheduleSalesHistoryReload() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _salesHistoryKey.currentState?.reload();
    });
  }

  void _scheduleCatalogRefreshAfterReturn() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _dashboardKey.currentState?.refreshCatalog();
    });
  }

  String _panelActorCode(AdminStaffSession? session) =>
      session?.promoCode ?? 'ADMIN';

  List<Widget> _adminPages(bool isSuperAdmin, AdminStaffSession? session) => [
        JewelryAdminDashboard(
          key: _dashboardKey,
          onPosSaleArchived: _scheduleSalesHistoryReload,
          onProductTransfersChanged: _refreshTransfersBadge,
        ),
        ProductTransfersScreen(
          actorCode: _panelActorCode(session),
          onTransfersMutated: _refreshTransfersBadge,
        ),
        InventoryRevisionScreen(
          database: _database,
          scannerDisplayName:
              session?.name ?? (isSuperAdmin ? 'Админ' : 'Сотрудник'),
        ),
        SalesHistoryScreen(
          key: _salesHistoryKey,
          onProductReturned: _scheduleCatalogRefreshAfterReturn,
        ),
        if (isSuperAdmin)
          AdminOnlineOrdersScreen(
            key: _onlineOrdersKey,
            database: _database,
            packedByLabel: _packedByLabel(session, isSuperAdmin),
            onOrdersChanged: _refreshOnlineOrdersBadge,
          ),
        if (isSuperAdmin) StaffManagementScreen(database: _database),
        if (isSuperAdmin)
          AdminBonusManagementScreen(database: _database),
        if (isSuperAdmin)
          ScrapMetalIntakeScreen(
            database: _database,
            actorCode: _panelActorCode(session),
            onCancelToDashboard: () => setState(() => _selectedIndex = 0),
            onScrapIntakesMutated: _refreshScrapIntakeBadge,
          ),
      ];

  List<Widget> _sellerPages(AdminStaffSession session) => [
        JewelryAdminDashboard(
          key: _dashboardKey,
          sellerStaffMode: true,
          presetSellerPromoCode: session.promoCode,
          presetSellerName: session.name,
          onSellerShiftStoreChanged: () {
            if (mounted) setState(() {});
          },
          onPosSaleArchived: _scheduleSalesHistoryReload,
          onProductTransfersChanged: _refreshTransfersBadge,
        ),
        SellerMyPayrollScreen(
          promoCode: session.promoCode,
          sellerName: session.name,
          database: _database,
        ),
        ScrapMetalIntakeScreen(
          database: _database,
          initialSellerCode: session.promoCode,
          initialSellerName: session.name,
          actorCode: session.promoCode,
          onCancelToDashboard: () => setState(() => _selectedIndex = 0),
        ),
        SalesHistoryScreen(
          key: _salesHistoryKey,
          onProductReturned: _scheduleCatalogRefreshAfterReturn,
        ),
        AdminOnlineOrdersScreen(
          key: _onlineOrdersKey,
          database: _database,
          packedByLabel: _packedByLabel(session, false),
          onOrdersChanged: _refreshOnlineOrdersBadge,
        ),
        ProductTransfersScreen(
          actorCode: session.promoCode,
          onTransfersMutated: _refreshTransfersBadge,
        ),
        InventoryRevisionScreen(
          database: _database,
          scannerDisplayName: session.name,
        ),
        DraftIntakeScreen(
          database: _database,
          sellerStaffMode: true,
          actorCode: session.promoCode,
          onTransfersMutated: _refreshTransfersBadge,
        ),
      ];

  Future<void> _endSellerShift() async {
    final promo = _staffSession?.promoCode;
    if (promo != null && promo.trim().isNotEmpty) {
      await SellerShiftStoreSession.clearForStaff(promo);
    }
    await AdminStaffSessionStore.clearActiveSession();
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  void _exitAdminPanel() {
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  static const _exitAdminNavLabel = 'Выйти из админки';
  static const _batchLabelPrintNavLabel = 'Печать бирок';

  bool _isNavActionLabel(String label) =>
      label == _exitAdminNavLabel ||
      label == _batchLabelPrintNavLabel ||
      label == _newYearThemeNavLabel;

  Future<void> _toggleNewYearTheme({bool closeDrawer = false}) async {
    final controller = SeasonalThemeScope.of(context);
    final next = !controller.isNewYearThemeEnabled;
    await controller.setNewYearThemeEnabled(next);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          next ? 'Новогодняя тема включена' : 'Новогодняя тема выключена',
        ),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
    if (closeDrawer) {
      Navigator.of(context).pop();
    }
  }

  int _navPageCount(
    List<({IconData icon, IconData selectedIcon, String label})> destinations,
    bool sellerMode,
  ) {
    if (sellerMode) return destinations.length;
    return destinations.where((d) => !_isNavActionLabel(d.label)).length;
  }

  Future<void> _openQrTerminal() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const SellerTerminalScreen(),
      ),
    );
  }

  NavigationRailDestination _buildNavDestination({
    required ({IconData icon, IconData selectedIcon, String label}) dest,
    required int index,
    required int transfersTabIndex,
    required int revisionTabIndex,
    required int onlineOrdersTabIndex,
    required int scrapIntakeTabIndex,
    required bool revisionActive,
    required int inTransitCount,
    required int unpackedOnlineOrdersCount,
    required int pendingScrapIntakeCount,
    required bool railExtended,
  }) {
    final isTransfers = index == transfersTabIndex;
    final isRevision = index == revisionTabIndex;
    final isOnlineOrders =
        onlineOrdersTabIndex >= 0 && index == onlineOrdersTabIndex;
    final isScrapIntake =
        scrapIntakeTabIndex >= 0 && index == scrapIntakeTabIndex;
    final badgeCount = isTransfers
        ? inTransitCount
        : (isOnlineOrders
            ? unpackedOnlineOrdersCount
            : (isScrapIntake ? pendingScrapIntakeCount : 0));

    Widget icon = Icon(dest.icon);
    Widget selectedIcon = Icon(dest.selectedIcon);
    if (badgeCount > 0) {
      icon = AdminNavIconWithBadge(icon: icon, count: badgeCount);
      selectedIcon =
          AdminNavIconWithBadge(icon: selectedIcon, count: badgeCount);
    } else if (isRevision && revisionActive) {
      icon = Badge(
        backgroundColor: const Color(0xFF1B5E20),
        smallSize: 10,
        child: icon,
      );
      selectedIcon = Badge(
        backgroundColor: const Color(0xFF1B5E20),
        smallSize: 10,
        child: selectedIcon,
      );
    }

    final label = (isTransfers || isOnlineOrders || isScrapIntake) && railExtended
        ? Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(child: Text(dest.label)),
              if (badgeCount > 0) ...[
                const SizedBox(width: 8),
                AdminNavCountBadge(count: badgeCount),
              ],
            ],
          )
        : isRevision && railExtended && revisionActive
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(child: Text(dest.label)),
                  const SizedBox(width: 6),
                  Text(
                    'Идёт',
                    style: AppTypography.caption(
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF1B5E20),
                    ),
                  ),
                ],
              )
            : dest.label == _newYearThemeNavLabel
                ? Text(
                    railExtended
                        ? '${dest.label} · ${SeasonalThemeScope.maybeOf(context)?.isNewYearThemeEnabled == true ? 'Вкл' : 'Выкл'}'
                        : dest.label,
                  )
                : Text(dest.label);

    return NavigationRailDestination(
      icon: icon,
      selectedIcon: selectedIcon,
      label: label,
    );
  }

  void _onSelectDestination(
    int index, {
    required bool sellerMode,
    required List<({IconData icon, IconData selectedIcon, String label})>
        destinations,
    required int transfersTabIndex,
    bool closeDrawer = false,
  }) {
    if (!sellerMode) {
      final label = destinations[index].label;
      if (label == _exitAdminNavLabel) {
        _exitAdminPanel();
        return;
      }
      if (label == _batchLabelPrintNavLabel) {
        unawaited(BatchLabelPrintDialog.show(context, database: _database));
        if (closeDrawer) Navigator.of(context).pop();
        return;
      }
      if (label == _newYearThemeNavLabel) {
        unawaited(_toggleNewYearTheme(closeDrawer: closeDrawer));
        return;
      }
    }
    setState(() => _selectedIndex = index);
    if (destinations[index].label == _onlineOrdersNavLabel) {
      unawaited(_refreshOnlineOrdersBadge());
      unawaited(_refreshGooglePlayInstallsStats());
      _onlineOrdersKey.currentState?.reload();
    }
    if ((!sellerMode && index == _salesHistoryTabIndex) ||
        (sellerMode && index == _sellerSalesHistoryTabIndex)) {
      _scheduleSalesHistoryReload();
    }
    if (index == transfersTabIndex) {
      _refreshTransfersBadge();
    }
    if (destinations[index].label == _scrapIntakeNavLabel) {
      unawaited(_refreshScrapIntakeBadge());
    }
    if (closeDrawer) {
      Navigator.of(context).pop();
    }
  }

  List<int> _compactBottomTabIndices({
    required bool sellerMode,
    required bool isSuperAdmin,
  }) {
    if (sellerMode) {
      return const [0, 3, 2, 4];
    }
    if (isSuperAdmin) {
      return const [0, 3, 7, 2];
    }
    return const [0, 3, 2, 1];
  }

  int _compactBottomNavSelected(
    int pageIndex,
    List<int> quickIndices,
  ) {
    final hit = quickIndices.indexOf(pageIndex);
    if (hit >= 0) return hit;
    return quickIndices.length;
  }

  Widget _buildShellDrawer({
    required bool sellerMode,
    required bool isSuperAdmin,
    required AdminStaffSession? session,
    required List<({IconData icon, IconData selectedIcon, String label})>
        destinations,
    required int safeIndex,
    required int transfersTabIndex,
    required int revisionTabIndex,
    required int onlineOrdersTabIndex,
    required int scrapIntakeTabIndex,
    required int inTransitCount,
    required int unpackedOnlineOrdersCount,
    required int pendingScrapIntakeCount,
    required bool revisionActive,
    required int pageCount,
  }) {
    return Drawer(
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DrawerHeader(
              margin: EdgeInsets.zero,
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              decoration: const BoxDecoration(color: AppColors.cardBackground),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Доктор Ювелирка',
                    style: AppTypography.heading(fontSize: 18),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    sellerMode && session != null
                        ? 'Смена: ${session.name} · филиалы ICN · ANS'
                        : 'Админ-панель · филиалы ICN · ANS',
                    style: AppTypography.productMeta(),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: destinations.length,
                itemBuilder: (context, index) {
                  final dest = destinations[index];
                  if (!sellerMode && dest.label == _newYearThemeNavLabel) {
                    final enabled =
                        SeasonalThemeScope.maybeOf(context)?.isNewYearThemeEnabled ??
                            false;
                    return ListTile(
                      leading: Icon(
                        enabled ? Icons.ac_unit : Icons.auto_awesome_outlined,
                      ),
                      title: Text(dest.label),
                      subtitle: Text(enabled ? 'Вкл' : 'Выкл'),
                      onTap: () => _onSelectDestination(
                        index,
                        sellerMode: sellerMode,
                        destinations: destinations,
                        transfersTabIndex: transfersTabIndex,
                        closeDrawer: true,
                      ),
                    );
                  }
                  if (!sellerMode && _isNavActionLabel(dest.label)) {
                    return ListTile(
                      leading: Icon(dest.icon),
                      title: Text(dest.label),
                      onTap: () => _onSelectDestination(
                        index,
                        sellerMode: sellerMode,
                        destinations: destinations,
                        transfersTabIndex: transfersTabIndex,
                        closeDrawer: true,
                      ),
                    );
                  }
                  final selected = index == safeIndex;
                  final isTransfers = index == transfersTabIndex;
                  final isRevision = index == revisionTabIndex;
                  final isOnlineOrders = onlineOrdersTabIndex >= 0 &&
                      index == onlineOrdersTabIndex;
                  final isScrapIntake = scrapIntakeTabIndex >= 0 &&
                      index == scrapIntakeTabIndex;

                  Widget? trailing;
                  if (isTransfers && inTransitCount > 0) {
                    trailing = AdminNavCountBadge(count: inTransitCount);
                  } else if (isOnlineOrders && unpackedOnlineOrdersCount > 0) {
                    trailing =
                        AdminNavCountBadge(count: unpackedOnlineOrdersCount);
                  } else if (isScrapIntake && pendingScrapIntakeCount > 0) {
                    trailing =
                        AdminNavCountBadge(count: pendingScrapIntakeCount);
                  } else if (isRevision && revisionActive) {
                    trailing = Text(
                      'Идёт',
                      style: AppTypography.caption(
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF1B5E20),
                      ),
                    );
                  }

                  return ListTile(
                    leading: Icon(
                      selected ? dest.selectedIcon : dest.icon,
                      color: selected ? AppColors.accent : null,
                    ),
                    title: Text(dest.label),
                    trailing: trailing,
                    selected: selected,
                    onTap: () => _onSelectDestination(
                      index,
                      sellerMode: sellerMode,
                      destinations: destinations,
                      transfersTabIndex: transfersTabIndex,
                      closeDrawer: true,
                    ),
                  );
                },
              ),
            ),
            if (sellerMode && session != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                child: OutlinedButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                    unawaited(_endSellerShift());
                  },
                  child: const Text('Выйти из смены'),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCompactBottomBar({
    required int safeIndex,
    required bool sellerMode,
    required bool isSuperAdmin,
    required List<({IconData icon, IconData selectedIcon, String label})>
        destinations,
    required int transfersTabIndex,
  }) {
    final quickIndices =
        _compactBottomTabIndices(sellerMode: sellerMode, isSuperAdmin: isSuperAdmin);
    final navSelected = _compactBottomNavSelected(safeIndex, quickIndices);

    NavigationDestination destForIndex(int pageIndex) {
      final d = destinations[pageIndex];
      return NavigationDestination(
        icon: Icon(d.icon),
        selectedIcon: Icon(d.selectedIcon),
        label: _shortBottomLabel(d.label),
      );
    }

    return NavigationBar(
      selectedIndex: navSelected,
      onDestinationSelected: (barIndex) {
        if (barIndex == quickIndices.length) {
          _scaffoldKey.currentState?.openDrawer();
          return;
        }
        _onSelectDestination(
          quickIndices[barIndex],
          sellerMode: sellerMode,
          destinations: destinations,
          transfersTabIndex: transfersTabIndex,
        );
      },
      destinations: [
        for (final pageIndex in quickIndices) destForIndex(pageIndex),
        const NavigationDestination(
          icon: Icon(Icons.more_horiz),
          selectedIcon: Icon(Icons.menu),
          label: 'Ещё',
        ),
      ],
    );
  }

  static String _shortBottomLabel(String label) {
    if (label == 'Ревизия') return 'Ревизия';
    if (label.length <= 12) return label;
    if (label.startsWith('История')) return 'История';
    if (label.startsWith('Приёмка лома')) return 'Лом';
    if (label == 'Витрина / Касса') return 'Витрина';
    if (label == 'Рабочий стол') return 'Витрина';
    return label.split(' ').first;
  }

  @override
  Widget build(BuildContext context) {
    if (!_sessionReady) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final profile = ProfileScope.of(context);
    final isSuperAdmin = AdminAccess.isSuperAdmin(
      supabaseUser: Supabase.instance.client.auth.currentUser,
      localPanelAdmin: profile.isLocalAdminAuthenticated,
    );
    final sellerMode = _isSellerStaffMode(isSuperAdmin);
    final session = _staffSession;

    if (!isSuperAdmin && session == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Нет доступа')),
        body: Center(
          child: Text(
            'Смена не открыта. Войдите через профиль (5 тапов).',
            style: AppTypography.productMeta(),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    final pages =
        sellerMode && session != null
            ? _sellerPages(session)
            : _adminPages(isSuperAdmin, session);

    final width = MediaQuery.sizeOf(context).width;
    final useSideRail = width >= _wideNavBreakpoint;
    final railExtended = width >= 960;
    final useCompactNav = !useSideRail;

  Widget buildShell({
    required List<({IconData icon, IconData selectedIcon, String label})>
        destinations,
  }) {
    final pageCount = _navPageCount(destinations, sellerMode);
    final safeIndex = _selectedIndex.clamp(0, pageCount - 1);
    if (safeIndex != _selectedIndex) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _selectedIndex = safeIndex);
      });
    }

    final transfersTabIndex =
        destinations.indexWhere((d) => d.label == 'Трансферы');
    final revisionTabIndex =
        destinations.indexWhere((d) => d.label == _revisionNavLabel);
    final onlineOrdersTabIndex =
        destinations.indexWhere((d) => d.label == _onlineOrdersNavLabel);
    final scrapIntakeTabIndex =
        destinations.indexWhere((d) => d.label == _scrapIntakeNavLabel);
    final showGooglePlayBadge = isSuperAdmin &&
        !sellerMode &&
        onlineOrdersTabIndex >= 0 &&
        safeIndex == onlineOrdersTabIndex;

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: AppColors.background,
      drawer: useCompactNav
          ? ListenableBuilder(
              listenable: Listenable.merge([
                _transfersInTransitCounter,
                _inventoryActiveCounter,
              ]),
              builder: (context, _) {
                return _buildShellDrawer(
                  sellerMode: sellerMode,
                  isSuperAdmin: isSuperAdmin,
                  session: session,
                  destinations: destinations,
                  safeIndex: safeIndex,
                  transfersTabIndex: transfersTabIndex,
                  revisionTabIndex: revisionTabIndex,
                  onlineOrdersTabIndex: onlineOrdersTabIndex,
                  scrapIntakeTabIndex: scrapIntakeTabIndex,
                  inTransitCount: _transfersInTransitCounter.count,
                  unpackedOnlineOrdersCount: _unpackedOnlineOrdersCount,
                  pendingScrapIntakeCount: _pendingScrapIntakeCount,
                  revisionActive: _inventoryActiveCounter.hasActiveSession,
                  pageCount: pageCount,
                );
              },
            )
          : null,
      appBar: AppBar(
        automaticallyImplyLeading: useCompactNav,
        title: Text(
          _title(
            isSuperAdmin: isSuperAdmin,
            sellerMode: sellerMode,
            index: safeIndex,
            destCount: destinations.length,
          ),
          style: AppTypography.heading(fontSize: 20),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          if (showGooglePlayBadge)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Center(
                child: _GooglePlayInstallsAppBarBadge(
                  count: _googlePlayInstallsStats.count,
                  syncLabel: _formatGooglePlaySyncKst(
                    _googlePlayInstallsStats.syncedAt,
                  ),
                  compact: width < 520,
                ),
              ),
            ),
          if (sellerMode && session != null) ...[
            if (width >= 520)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Center(
                  child: Text(
                    'Смена: ${session.name}',
                    style: AppTypography.caption(fontWeight: FontWeight.w700),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            Builder(
              builder: (context) {
                final store = _dashboardKey.currentState?.sellerShiftStoreCode;
                if (store == null) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Center(
                    child: SellerShiftStoreBadge(
                      storeCode: store,
                      labelPrefix: 'Магазин смены',
                      onTap: () {
                        unawaited(
                          _dashboardKey.currentState?.changeSellerShiftStore(),
                        );
                      },
                    ),
                  ),
                );
              },
            ),
            if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android)
              IconButton(
                tooltip: 'QR-терминал',
                onPressed: _openQrTerminal,
                icon: const Icon(Icons.qr_code_scanner_outlined),
              ),
            if (!useCompactNav)
              TextButton(
                onPressed: _endSellerShift,
                child: const Text('Выйти из смены'),
              ),
          ],
        ],
      ),
      bottomNavigationBar: useCompactNav
          ? ListenableBuilder(
              listenable: _transfersInTransitCounter,
              builder: (context, _) {
                return _buildCompactBottomBar(
                  safeIndex: safeIndex,
                  sellerMode: sellerMode,
                  isSuperAdmin: isSuperAdmin,
                  destinations: destinations,
                  transfersTabIndex: transfersTabIndex,
                );
              },
            )
          : null,
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (useSideRail)
            ListenableBuilder(
              listenable: Listenable.merge([
                _transfersInTransitCounter,
                _inventoryActiveCounter,
              ]),
              builder: (context, _) {
                final inTransitCount = _transfersInTransitCounter.count;
                final revisionActive = _inventoryActiveCounter.hasActiveSession;
                return NavigationRail(
                  selectedIndex: safeIndex,
                  extended: railExtended,
                  labelType: railExtended
                      ? NavigationRailLabelType.none
                      : NavigationRailLabelType.selected,
                  backgroundColor: AppColors.cardBackground,
                  selectedIconTheme:
                      const IconThemeData(color: AppColors.accent),
                  selectedLabelTextStyle:
                      AppTypography.caption(fontWeight: FontWeight.w700),
                  unselectedLabelTextStyle: AppTypography.productMeta(),
                  onDestinationSelected: (index) => _onSelectDestination(
                    index,
                    sellerMode: sellerMode,
                    destinations: destinations,
                    transfersTabIndex: transfersTabIndex,
                  ),
                  destinations: [
                    for (var i = 0; i < destinations.length; i++)
                      _buildNavDestination(
                        dest: destinations[i],
                        index: i,
                        transfersTabIndex: transfersTabIndex,
                        revisionTabIndex: revisionTabIndex,
                        onlineOrdersTabIndex: onlineOrdersTabIndex,
                        scrapIntakeTabIndex: scrapIntakeTabIndex,
                        revisionActive: revisionActive,
                        inTransitCount: inTransitCount,
                        unpackedOnlineOrdersCount: _unpackedOnlineOrdersCount,
                        pendingScrapIntakeCount: _pendingScrapIntakeCount,
                        railExtended: railExtended,
                      ),
                  ],
                );
              },
            ),
          if (useSideRail) const VerticalDivider(width: 1),
          Expanded(
            child: IndexedStack(
              index: safeIndex,
              children: pages,
            ),
          ),
        ],
      ),
    );
  }

    final seasonal = SeasonalThemeScope.maybeOf(context);
    if (sellerMode || seasonal == null) {
      final destinations = sellerMode
          ? _sellerDestinations()
          : _adminDestinations(
              isSuperAdmin,
              newYearThemeEnabled: false,
            );
      return buildShell(destinations: destinations);
    }

    return ListenableBuilder(
      listenable: seasonal,
      builder: (context, _) {
        final destinations = _adminDestinations(
          isSuperAdmin,
          newYearThemeEnabled: seasonal.isNewYearThemeEnabled,
        );
        return buildShell(destinations: destinations);
      },
    );
  }
}

class _GooglePlayInstallsAppBarBadge extends StatelessWidget {
  const _GooglePlayInstallsAppBarBadge({
    required this.count,
    required this.syncLabel,
    required this.compact,
  });

  final int? count;
  final String syncLabel;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final countLabel = count != null ? '$count' : '—';
    final titleStyle = AppTypography.caption(fontWeight: FontWeight.w700)
        .copyWith(fontSize: compact ? 11 : 12);
    final metaStyle = AppTypography.productMeta().copyWith(
      fontSize: 10,
      height: 1.1,
      color: AppColors.textSecondary,
    );

    return Tooltip(
      message: syncLabel.isNotEmpty ? syncLabel : 'Google Play installs',
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: compact ? 118 : 164),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 6 : 8,
            vertical: compact ? 3 : 4,
          ),
          decoration: BoxDecoration(
            color: AppColors.cardBackground,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.shop_outlined,
                size: compact ? 16 : 18,
                color: AppColors.textSecondary,
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Google Play: $countLabel',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: titleStyle,
                    ),
                    if (syncLabel.isNotEmpty && !compact)
                      Text(
                        syncLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: metaStyle,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}