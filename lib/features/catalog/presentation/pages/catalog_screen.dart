import 'package:flutter/material.dart';

import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/l10n/catalog_ui_localizations.dart';
import '../../../../core/l10n/localized_text.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/models/product_item.dart';
import '../../../../shared/providers/catalog_controller.dart';
import '../../../../shared/providers/catalog_scope.dart';
import '../../domain/models/catalog_constants.dart';
import '../widgets/catalog_category_chips.dart';
import '../widgets/catalog_desktop_filter_sidebar.dart';
import '../widgets/catalog_filter_drawer.dart';
import '../widgets/catalog_product_grid.dart';
import '../../../../shared/widgets/merchant_legal_widgets.dart';
import '../widgets/catalog_search_bar.dart';

/// Экран каталога: server-side faceted search + infinite scroll.
class CatalogScreen extends StatefulWidget {
  const CatalogScreen({super.key});

  static const double _desktopBreakpoint = 960;

  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  final _scrollController = ScrollController();
  CatalogController? _catalog;

  CatalogFilterState _draftFilters = const CatalogFilterState();
  CatalogFilterState _desktopDraftFilters = const CatalogFilterState();
  bool _showScrollToTop = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final catalog = CatalogScope.of(context);
      _catalog = catalog;
      catalog.addListener(_syncSearchFieldFromCatalog);
      if (catalog.products.isEmpty && !catalog.isLoading) {
        catalog.refreshBrowse();
      }
      setState(() => _desktopDraftFilters = catalog.appliedDesktopFilters);
      _syncSearchFieldFromCatalog();
    });
  }

  @override
  void dispose() {
    _catalog?.removeListener(_syncSearchFieldFromCatalog);
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _syncSearchFieldFromCatalog() {
    if (!mounted || _searchFocus.hasFocus) return;
    final q = (_catalog ?? CatalogScope.of(context)).searchQuery;
    if (_searchController.text.trim() != q) {
      _searchController.text = q;
      _searchController.selection = TextSelection.collapsed(offset: q.length);
    }
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final showTop = _scrollController.offset > 450;
    if (showTop != _showScrollToTop) {
      setState(() => _showScrollToTop = showTop);
    }
    final catalog = CatalogScope.of(context);
    final position = _scrollController.position;
    if (position.maxScrollExtent <= 0) return;
    if (position.pixels >= position.maxScrollExtent * 0.8) {
      catalog.loadNextPage();
    }
  }

  Future<void> _scrollToTop() async {
    if (!_scrollController.hasClients) return;
    await _scrollController.animateTo(
      0,
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
    );
  }

  Widget _catalogScrollStack({required Widget child}) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        if (_showScrollToTop)
          Positioned(
            right: 14,
            bottom: 16,
            child: Material(
              color: Colors.black.withValues(alpha: 0.62),
              shape: const CircleBorder(),
              elevation: 4,
              shadowColor: Colors.black.withValues(alpha: 0.35),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: _scrollToTop,
                child: const SizedBox(
                  width: 42,
                  height: 42,
                  child: Icon(
                    Icons.keyboard_double_arrow_up_rounded,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  void _openFilters() {
    final catalog = CatalogScope.of(context);
    final draft = _sizesForDrawer(catalog.appliedDrawerFilters);
    setState(() => _draftFilters = draft);
    catalog.scheduleDrawerMatchCount(draft);
    _scaffoldKey.currentState?.openEndDrawer();
  }

  CatalogFilterState _sizesForDrawer(CatalogFilterState draft) {
    final kept = catalogSizesKeptForCategories(
      draft.selectedSizes,
      draft.selectedCategories,
    );
    if (kept.length == draft.selectedSizes.length &&
        kept.containsAll(draft.selectedSizes)) {
      return draft;
    }
    return draft.copyWith(selectedSizes: kept);
  }

  void _applyFilters() {
    CatalogScope.of(context).applyDrawerFilters(_draftFilters);
    Navigator.of(context).pop();
  }

  void _resetFilters() {
    const draft = CatalogFilterState();
    setState(() => _draftFilters = draft);
    final catalog = CatalogScope.of(context);
    catalog.resetDrawerFilters();
    catalog.scheduleDrawerMatchCount(draft);
  }

  void _applyDesktopFilters() {
    final catalog = CatalogScope.of(context);
    catalog.applyDesktopSidebarFilters(_desktopDraftFilters);
    setState(() => _desktopDraftFilters = catalog.appliedDesktopFilters);
  }

  void _resetDesktopFilters() {
    final catalog = CatalogScope.of(context);
    catalog.resetDesktopSidebarFilters();
    setState(() {
      _desktopDraftFilters = const CatalogFilterState();
      _searchController.clear();
    });
  }

  void _resetMobileBrowseFilters() {
    CatalogScope.of(context).resetAllBrowseFilters();
    _searchController.clear();
  }

  Widget _buildCatalogSlivers({
    required CatalogController catalog,
    required List<ProductItem> products,
    required bool isDesktop,
  }) {
    return CustomScrollView(
      controller: _scrollController,
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(isDesktop ? 24 : 16, 8, 16, 0),
            child: Text(
              context.l10n.catalog,
              style: AppTypography.heading(fontSize: 24),
            ),
          ),
        ),
        if (!isDesktop)
          SliverToBoxAdapter(
            child: CatalogSearchBar(
              controller: _searchController,
              focusNode: _searchFocus,
              activeFilterCount: catalog.browseFilterActiveCount,
              onFilterTap: _openFilters,
              onChanged: catalog.setSearchQuery,
            ),
          ),
        if (!isDesktop && catalog.browseFilterActiveCount > 0)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.accent),
                    ),
                    child: Text(
                      catalogUiTrFormat(
                        CatalogUiStringKeys.activeFilters,
                        context.langCode,
                        {'count': catalog.browseFilterActiveCount},
                      ),
                      style: AppTypography.caption(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w600,
                      ).copyWith(fontSize: 12),
                    ),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: _resetMobileBrowseFilters,
                    child: Text(
                      catalogUiTr(CatalogUiStringKeys.reset, context.langCode),
                      style: AppTypography.caption(
                        color: AppColors.accent,
                        fontWeight: FontWeight.w700,
                      ).copyWith(fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
          ),
        const SliverToBoxAdapter(child: SizedBox(height: 12)),
        if (!isDesktop)
          SliverToBoxAdapter(
            child: CatalogCategoryChips(
              selectedCategories: catalog.selectedCategories,
              onCategoryToggle: catalog.toggleCategoryFilter,
            ),
          ),
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              isDesktop ? 24 : 16,
              16,
              16,
              12,
            ),
            child: Text(
              _buildSummaryLabel(
                catalog,
                products.length,
                isDesktop,
                context.langCode,
              ),
              style: AppTypography.caption(
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w500,
              ).copyWith(fontSize: 13),
            ),
          ),
        ),
        if (catalog.isLoading && products.isEmpty)
          const SliverFillRemaining(
            hasScrollBody: false,
            child: Center(child: CircularProgressIndicator()),
          )
        else
          CatalogProductGrid(products: products),
        if (products.isNotEmpty && catalog.hasMore)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: CircularProgressIndicator()),
            ),
          ),
        const SliverToBoxAdapter(child: MerchantLegalCompactFooter()),
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final catalog = CatalogScope.of(context);
    final isDesktop =
        MediaQuery.sizeOf(context).width >= CatalogScreen._desktopBreakpoint;
    final products = catalog.visibleBrowseProducts;

    return AnimatedBuilder(
      animation: catalog,
      builder: (context, _) {
        if (isDesktop) {
          final visibleCount = catalog.visibleBrowseProducts.length;
          return Scaffold(
            backgroundColor: AppColors.background,
            body: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CatalogDesktopFilterSidebar(
                  draftFilters: _desktopDraftFilters,
                  resultCount: visibleCount,
                  onDraftChanged: (filters) {
                    setState(() => _desktopDraftFilters = filters);
                  },
                  onClientPreview: catalog.setClientBrowseFilters,
                  onApply: _applyDesktopFilters,
                  onReset: _resetDesktopFilters,
                ),
                Expanded(
                  child: SafeArea(
                    child: _catalogScrollStack(
                      child: _buildCatalogSlivers(
                        catalog: catalog,
                        products: products,
                        isDesktop: true,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        return Scaffold(
          key: _scaffoldKey,
          backgroundColor: AppColors.background,
          endDrawer: CatalogFilterDrawer(
            draftFilters: _draftFilters,
            resultCount: catalog.drawerMatchCount,
            countReady: catalog.drawerMatchCountReady,
            onDraftChanged: (filters) {
              final draft = _sizesForDrawer(filters);
              setState(() => _draftFilters = draft);
              catalog.scheduleDrawerMatchCount(draft);
            },
            onApply: _applyFilters,
            onReset: _resetFilters,
          ),
          body: SafeArea(
            child: _catalogScrollStack(
              child: _buildCatalogSlivers(
                catalog: catalog,
                products: products,
                isDesktop: false,
              ),
            ),
          ),
        );
      },
    );
  }

  String _buildSummaryLabel(
    CatalogController catalog,
    int visibleCount,
    bool isDesktop,
    String languageCode,
  ) {
    if (catalog.isLoading && visibleCount == 0) {
      return catalogUiTr(CatalogUiStringKeys.loadingCatalog, languageCode);
    }
    final loaded = catalog.hasMore
        ? catalogUiTr(CatalogUiStringKeys.loadedSuffix, languageCode)
        : '';
    final categoryLabels = catalog.selectedCategories
        .map((c) => LocalizedText.attribute(c, languageCode: languageCode))
        .join(', ');
    if (isDesktop) {
      if (catalog.selectedCategories.isEmpty) {
        return '${catalogUiTrFormat(CatalogUiStringKeys.allItemsCount, languageCode, {'count': visibleCount})}$loaded';
      }
      return '${catalogUiTrFormat(CatalogUiStringKeys.categorySummary, languageCode, {
        'labels': categoryLabels,
        'count': visibleCount,
      })}$loaded';
    }
    if (catalog.selectedCategories.isEmpty) {
      return catalog.hasMore
          ? catalogUiTrFormat(
              CatalogUiStringKeys.allItemsCountMore,
              languageCode,
              {'count': visibleCount},
            )
          : catalogUiTrFormat(
              CatalogUiStringKeys.allItemsCount,
              languageCode,
              {'count': visibleCount},
            );
    }
    return catalog.hasMore
        ? catalogUiTrFormat(
            CatalogUiStringKeys.categorySummaryMore,
            languageCode,
            {'labels': categoryLabels, 'count': visibleCount},
          )
        : catalogUiTrFormat(
            CatalogUiStringKeys.categorySummary,
            languageCode,
            {'labels': categoryLabels, 'count': visibleCount},
          );
  }
}
