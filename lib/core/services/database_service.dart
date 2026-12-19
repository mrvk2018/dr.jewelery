import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:image/image.dart' as img;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/catalog/domain/models/catalog_constants.dart';
import '../../features/catalog/domain/utils/catalog_server_filter_utils.dart';
import '../../features/catalog/domain/utils/catalog_subtype_filter_utils.dart';
import '../../features/admin/domain/admin_pos_archive_result.dart';
import '../../features/admin/domain/draft_delete_result.dart';
import '../../features/admin/domain/draft_store_location_result.dart';
import '../../features/admin/domain/draft_activate_result.dart';
import '../../features/admin/domain/product_delete_result.dart';
import '../../features/admin/domain/draft_update_result.dart';
import '../../features/admin/domain/admin_pos_sale_exception.dart';
import '../../features/admin/domain/models/staff_toss_order_draft.dart';
import '../../features/admin/domain/models/online_sales_report_models.dart';

import '../auth/oauth_callback_bus.dart';
import '../auth/oauth_redirect_to.dart';
import '../constants/supabase_config.dart';
import '../utils/product_gallery_urls.dart';
import '../utils/storage_sku_safe.dart';
import '../utils/round_krw_up_1000.dart';
import '../utils/product_size_utils.dart';
import '../utils/store_location_utils.dart';
import '../../features/profile/domain/models/order_item.dart';
import '../../features/profile/domain/models/user_profile.dart';
import '../../shared/models/feedback_item.dart';
import '../../shared/models/product_item.dart';
import '../../shared/models/app_marketing_settings.dart';
import '../../shared/models/bonus_and_promo_stats.dart';
import '../../shared/models/google_play_installs_stats.dart';
import '../../shared/models/promo_banner_item.dart';
import '../../shared/models/seller_item.dart';
import '../../shared/models/seller_login_option.dart';
import '../../shared/models/seller_referral_apply_result.dart';
import '../../shared/models/user_referral_apply_result.dart';
import '../../utils/jewelry_qr_parser.dart';
import 'device_secrets_store.dart';

export 'device_secrets_store.dart' show IntegrationKeys, DeviceSecretKeys;

/// Ключи device-кэша (SharedPreferences) и облачных снимков на устройстве.
abstract final class DatabaseCollections {
  static const products = 'cloud_products_krw_i18n_v2';
  static const feedback = 'cloud_feedback';
  static const sellers = 'cloud_sellers_v1';
  static const cart = 'dj_cart_v1';
  static const favorites = 'dj_favorites_v1';
  static const profileSession = 'dj_profile_session_v1';
  static const adminPinHash = DeviceSecretKeys.adminPinHash;
  static const adminDeviceClaimed = DeviceSecretKeys.adminDeviceClaimed;
  static const posApiKey = DeviceSecretKeys.posApiKey;
  static const tossApiKey = DeviceSecretKeys.tossApiKey;
}

/// Имена Postgres RPC / Edge-моста к MSSQL DrJaw (анти-дубль перед оплатой).
abstract final class SkladAvailabilityRpc {
  static const checkAvailability = 'check_sklad_availability';
  static const reserveForCheckout = 'reserve_product_for_checkout';
  static const releaseCheckout = 'release_product_checkout';
  static const confirmProductPaid = 'confirm_product_paid';
  static const skuParam = 'p_sku';
  static const productIdParam = 'p_id';
}

/// RPC бонусов checkout и promo-баннеров (migration 100).
abstract final class AppSettingsRpc {
  static const getGooglePlayInstallsStats = 'get_google_play_installs_stats';
}

abstract final class OnlineSalesReportRpc {
  static const getOnlineSalesReportSummary = 'get_online_sales_report_summary';
  static const listOnlineSalesReport = 'list_online_sales_report';
  static const dateFrom = 'p_date_from';
  static const dateTo = 'p_date_to';
  static const sellerQuery = 'p_seller_query';
  static const limit = 'p_limit';
  static const offset = 'p_offset';
}

abstract final class BonusPromoRpc {
  static const getBonusAndPromoStats = 'get_bonus_and_promo_stats';
  static const updateBonusAndPromoSettings = 'update_bonus_and_promo_settings';
  static const listAllPromoBannersForAdmin = 'list_all_promo_banners_for_admin';
  static const upsertPromoBanner = 'upsert_promo_banner';
  static const deletePromoBanner = 'delete_promo_banner';
}

/// Postgres RPC для профиля, реферала и маркетинга.
abstract final class ProfileBonusRpc {
  static const applySellerReferralPromo = 'apply_seller_referral_promo';
  static const promoCodeParam = 'p_promo_code';
  static const applyUserReferralCode = 'apply_user_referral_code';
  static const userReferralCodeParam = 'p_code';
}

/// SECURITY DEFINER RPC для админ-панели (обход RLS при anonymous JWT на клиенте).
abstract final class AdminOrdersRpc {
  static const adminEmail = 'dr.jewelry.korea@gmail.com';
  static const getAllOrders = 'get_all_orders_for_admin';
  static const adminEmailParam = 'p_admin_email';
}

/// RPC ручной продажи в админ-PWA (обход GRANT/RLS на products).
/// RPC приёмки лома (`scrap_metal_intakes`).
abstract final class ScrapMetalRpc {
  static const upsert = 'upsert_scrap_metal_intake';
  static const list = 'list_scrap_metal_intakes';
  static const writeOff = 'write_off_scrap_metal_intakes';
  static const delete = 'delete_scrap_metal_intake';
  static const payloadParam = 'p_payload';
  static const storeLocationParam = 'p_store_location';
  static const metalParam = 'p_metal';
  static const statusParam = 'p_status';
  static const dateFromParam = 'p_date_from';
  static const dateToParam = 'p_date_to';
  static const idsParam = 'p_ids';
  static const noteParam = 'p_note';
  static const idParam = 'p_id';
  static const initiateScrapTransfer = 'initiate_scrap_transfer';
  static const initiateScrapTransferBatch = 'initiate_scrap_transfer_batch';
  static const completeScrapTransfer = 'complete_scrap_transfer';
  static const completeScrapTransferBatch = 'complete_scrap_transfer_batch';
  static const cancelScrapTransfer = 'cancel_scrap_transfer';
  static const intakeIdParam = 'p_intake_id';
  static const intakeIdsParam = 'p_intake_ids';
  static const toStoreParam = 'p_to_store';
  static const senderCodeParam = 'p_sender_code';
  static const receiverCodeParam = 'p_receiver_code';
  static const initiatedByParam = 'p_initiated_by';
  static const receivedByParam = 'p_received_by';
}

/// Журнал лома по весу и пробе (migration 078).
abstract final class ScrapLedgerRpc {
  static const balances = 'get_scrap_balances';
  static const writeOff = 'write_off_scrap';
  static const list = 'list_scrap_ledger';

  static const branch = 'p_branch';
  static const purity = 'p_purity';
  static const weightG = 'p_weight_g';
  static const movementType = 'p_movement_type';
  static const recipientOrReason = 'p_recipient_or_reason';
  static const comment = 'p_comment';
  static const sellerCode = 'p_seller_code';
  static const filter = 'p_filter';
  static const dateFrom = 'p_date_from';
  static const dateTo = 'p_date_to';
  static const limit = 'p_limit';
  static const offset = 'p_offset';
}

abstract final class TransferRpc {
  static const createProductTransferById = 'create_product_transfer_by_id';
  static const completeProductTransferById = 'complete_product_transfer_by_id';
  static const cancelProductTransferById = 'cancel_product_transfer_by_id';
  static const listProductTransfers = 'list_product_transfers';
  static const sendDraftsBatchToAnsan = 'send_drafts_batch_to_ansan';
  static const sendDraftsToAnsanByIds = 'send_drafts_to_ansan_by_ids';
  static const draftProductIdsParam = 'p_ids';
  static const productIdParam = 'p_product_id';
  static const transferIdParam = 'p_transfer_id';
  static const actorCodeParam = 'p_actor_code';
  static const statusParam = 'p_status';
  static const storeParam = 'p_store';
  static const notesParam = 'p_notes';
}

typedef ProductGallerySkuLookup = ({
  List<String> images,
  List<String?> sourceGallerySlots,
});

typedef ScrapMetalUpsertResult = ({bool ok, String? id, String? error});
typedef ScrapMetalWriteOffResult = ({bool ok, int writtenOff, String? error});
typedef ScrapMetalDeleteResult = ({bool ok, String? error});
typedef ManualProductUpdateOutcome = ({bool ok, String? error});

abstract final class AdminCatalogRpc {
  static const markProductSoldManual = 'mark_product_sold_manual';
  static const archiveAdminPosSale = 'archive_admin_pos_sale';
  static const posSaleLinesParam = 'p_lines';
  static const posScrapPayloadParam = 'p_scrap_payload';
  static const posTradeInNetDeltaParam = 'p_trade_in_net_cash_delta_krw';
  static const posTradeInScrapTotalParam = 'p_trade_in_scrap_total_krw';
  static const posSellerNameParam = 'p_seller_name';
  static const posPaymentMethodParam = 'p_payment_method';
  static const posSellerCodeParam = 'p_seller_code';
  static const productIdParam = 'p_product_id';
  static const activateDraftBySku = 'activate_draft_product_by_sku';
  static const activateDraftById = 'activate_draft_product_by_id';
  static const activateDraftsByIds = 'activate_draft_products_by_ids';
  static const activateAllDrafts = 'activate_all_draft_products';
  static const draftNotesParam = 'p_notes';
  static const draftIdsParam = 'p_ids';
  static const adminGetProductGalleryContextBySku =
      'admin_get_product_gallery_context_by_sku';
  static const adminSetProductAdditionalImages =
      'admin_set_product_additional_images';
  static const adminSetProductGallerySlots = 'admin_set_product_gallery_slots';
  static const adminGetProductGalleryContextById =
      'admin_get_product_gallery_context_by_id';
  static const gallerySlotsParam = 'p_gallery_slots';
  static const findProductImagesBySku = 'find_product_images_by_sku';
  static const deleteDraftBySku = 'delete_draft_product_by_sku';
  static const deleteDraftProduct = 'delete_draft_product';
  static const setDraftStoreLocation = 'set_draft_product_store_location';
  static const updateDraftProduct = 'update_draft_product';
  static const adminUpdateManualProduct = 'admin_update_manual_product';
  static const adminInsertManualProduct = 'admin_insert_manual_product';
  static const draftStoreLocationParam = 'p_store_location';
  static const draftPayloadParam = 'p_payload';
  static const draftProductIdParam = 'p_id';
  static const processProductReturnManual = 'process_product_return_manual';
  static const deleteProductPermanently = 'delete_product_permanently';
  static const skuParam = 'p_sku';
  static const additionalImagesParam = 'p_additional_images';
}

abstract final class StaffOnlineOrdersRpc {
  static const getOnlineOrdersForStaff = 'get_online_orders_for_staff';
  static const setOnlineOrderPacked = 'set_online_order_packed';
  static const getRecentTossDraftsForStaff = 'get_recent_toss_drafts_for_staff';
  static const orderIdParam = 'p_order_id';
  static const isPackedParam = 'p_is_packed';
  static const packedByParam = 'p_packed_by';
}

abstract final class SellerAdminRpc {
  static const upsertSellerByAdmin = 'upsert_seller_by_admin';
  static const getActiveSellersForLogin = 'get_active_sellers_for_login';
  static const sellerLoginOrSetupPin = 'seller_login_or_setup_pin';
  static const promoCodeParam = 'p_promo_code';
  static const nameParam = 'p_name';
  static const isActiveParam = 'p_is_active';
  static const goldCommissionPercentParam = 'p_gold_commission_percent';
  static const silverCommissionPercentParam = 'p_silver_commission_percent';
  static const appGoldCommissionPercentParam = 'p_app_gold_commission_percent';
  static const appSilverCommissionPercentParam =
      'p_app_silver_commission_percent';
  static const appGoldBuyerDiscountPercentParam =
      'p_app_gold_buyer_discount_percent';
  static const appSilverBuyerDiscountPercentParam =
      'p_app_silver_buyer_discount_percent';
  static const loginPasswordParam = 'p_login_password';
  static const resetPinParam = 'p_reset_pin';
  static const phoneParam = 'p_phone';
  static const messengerContactParam = 'p_messenger_contact';
  static const loginPasswordField = 'p_password';
  static const loginPinField = 'p_pin';
}

abstract final class ReservationRpc {
  static const create = 'create_reservation';
  static const payBalance = 'pay_reservation_balance';
  static const cancel = 'cancel_reservation';
  static const list = 'list_reservations';
  static const activeCount = 'get_active_reservations_count';
  static const shiftCash = 'get_shift_cash_summary';

  static const lines = 'p_lines';
  static const totalAmount = 'p_total_amount_krw';
  static const deposit = 'p_deposit_krw';
  static const paymentAmount = 'p_payment_amount_krw';
  static const paymentMethod = 'p_payment_method';
  static const branch = 'p_branch';
  static const sellerName = 'p_seller_name';
  static const sellerCode = 'p_seller_code';
  static const customerName = 'p_customer_name';
  static const customerPhone = 'p_customer_phone';
  static const expiresAt = 'p_expires_at';
  static const comment = 'p_comment';
  static const reservationId = 'p_reservation_id';
  static const refundDeposit = 'p_refund_deposit';
  static const refundMethod = 'p_refund_method';
  static const filter = 'p_filter';
  static const search = 'p_search';
  static const limit = 'p_limit';
  static const offset = 'p_offset';
  static const dateFrom = 'p_date_from';
  static const dateTo = 'p_date_to';
}

abstract final class SellerPayrollRpc {
  static const attachSellerToSales = 'attach_seller_to_sales';
  static const skusParam = 'p_skus';
  static const sellerCodeParam = 'p_seller_code';
  static const sellerNameParam = 'p_seller_name';
  static const getSellerPayrollSummary = 'get_seller_payroll_summary';
  static const dateFromParam = 'p_date_from';
  static const dateToParam = 'p_date_to';
  static const getSellerSalesDetails = 'get_seller_sales_details';
  static const detailSellerCodeParam = 'p_seller_code';
  static const getMySellerPayrollSummary = 'get_my_seller_payroll_summary';
  static const getMySellerSalesDetails = 'get_my_seller_sales_details';
  static const myPromoCodeParam = 'p_promo_code';
}

/// RPC витрины и приёмки черновиков (Supabase Pro, схема products SSOT).
abstract final class CatalogFacetedRpc {
  static const getAdvancedFacetedProducts = 'get_advanced_faceted_products';
  static const searchDraftProducts = 'search_draft_products';
  static const countPendingDraftIntake = 'count_pending_draft_intake';
  static const metalTagsParam = 'metal_tags';
  static const categoryTagsParam = 'category_tags';
  static const advancedTagsParam = 'advanced_tags';
  static const minPriceParam = 'min_price';
  static const maxPriceParam = 'max_price';
  static const goldGramPriceParam = 'gold_gram_price';
  static const silverGramPriceParam = 'silver_gram_price';
  static const exactWeightParam = 'exact_weight';
  static const skuQueryParam = 'sku_query';
  static const sizeQueryParam = 'size_query';
  static const storeLocationParam = 'p_store_location';
  static const searchQueryParam = 'search_query';
  static const searchSoldProducts = 'search_sold_products';
  static const soldSearchSkuParam = 'p_sku';
  static const soldSearchWeightParam = 'p_weight';
  static const soldSearchDaysParam = 'p_days_limit';
  static const soldSearchDateFromParam = 'p_date_from';
  static const soldSearchDateToParam = 'p_date_to';
}

/// Ошибка RPC поиска проданных позиций (возврат на витрину).
class SoldProductsSearchException implements Exception {
  SoldProductsSearchException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// RPC кассы продавца (Android APK) и перемещений между магазинами.
abstract final class SellerPosRpc {
  static const processPosQrSale = 'process_pos_qr_sale';
  static const initiateProductTransfer = 'initiate_product_transfer';
  static const completeProductTransfer = 'complete_product_transfer';
  static const targetQrParam = 'target_qr';
  static const sellerCodeParam = 's_code';
  static const receiverCodeParam = 'r_code';
  static const toLocationParam = 'to_loc';
  static const discountPercentParam = 'discount_percent';
  static const deliveryFeeParam = 'delivery_fee_krw';
  static const saleTotalParam = 'sale_total_krw';
}

/// OAuth-провайдер для link identity (аноним → постоянный аккаунт).
enum OAuthLinkProvider {
  google,
  apple,
}

bool _parseSkladAvailabilityCheckResult(dynamic result) {
  if (result is num) return result.toInt() > 0;
  if (result is bool) return result;
  if (result is Map) {
    final dynamic available =
        result['available'] ?? result['is_available'] ?? result['success'];
    if (available is bool) return available;
    if (available is num) return available.toInt() > 0;
  }
  return false;
}

bool _parseReserveCheckoutResult(dynamic result) {
  if (result is bool) return result;
  if (result is Map) {
    final dynamic ok = result['success'] ?? result['reserved'];
    if (ok is bool) return ok;
  }
  return false;
}

Future<bool> _invokeCheckSkladAvailabilityRpc(
  SupabaseClient client,
  String sku,
) async {
  final result = await client.rpc(
    SkladAvailabilityRpc.checkAvailability,
    params: {SkladAvailabilityRpc.skuParam: sku},
  );
  return _parseSkladAvailabilityCheckResult(result);
}

Future<bool> _invokeReserveProductForCheckoutRpc(
  SupabaseClient client,
  String productId,
) async {
  final result = await client.rpc(
    SkladAvailabilityRpc.reserveForCheckout,
    params: {SkladAvailabilityRpc.productIdParam: productId},
  );
  return _parseReserveCheckoutResult(result);
}

Future<bool> _invokeReleaseProductCheckoutRpc(
  SupabaseClient client,
  String productId,
) async {
  final result = await client.rpc(
    SkladAvailabilityRpc.releaseCheckout,
    params: {SkladAvailabilityRpc.productIdParam: productId},
  );
  return _parseReserveCheckoutResult(result);
}

/// Отказ в чтении защищённой коллекции (например, инбокс обращений).
class SecurityException implements Exception {
  SecurityException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Контракт доступа к данным витрины, обращений и заказов.
///
/// Production: [CloudDatabaseService] — Supabase Pro (единственный SSOT каталога/заказов).
abstract class DatabaseService {
  /// Единственная фабрика для приложения (облачный режим).
  static DatabaseService create() {
    return CloudDatabaseService(
      supabaseUrl: SupabaseConfig.projectUrl,
      anonKey: SupabaseConfig.anonKey,
    );
  }
  /// Публичная витрина: чтение доступно гостю без авторизации.
  Future<List<ProductItem>> getProducts();

  /// Постраничная витрина с серверной (или локальной) faceted-фильтрацией.
  Future<List<ProductItem>> getProductsAdvancedQuery({
    required int offset,
    int limit = 40,
    String? searchQuery,
    String? skuIlikeQuery,
    List<String>? categories,
    List<String>? metals,
    List<String>? sizes,
    List<String>? inserts,
    List<String>? finenessTokens,
    int? minDiscountPercent,
    bool orderIdDescending = false,
    bool? orderSalePriceAscending,
    Set<String> ringSubtypes = const {},
    Set<String> earringSubtypes = const {},
    List<String> categoryIlikePatterns = const [],
    List<String> metalIlikePatterns = const [],
    List<String> insertIlikePatterns = const [],
    int? minSalePriceKrw,
    int? maxSalePriceKrw,
    double? minWeightGrams,
    double? maxWeightGrams,
  });

  /// COUNT активных товаров в наличии по тем же фильтрам, что и витрина.
  Future<int> countActiveCatalogProducts({
    String? searchQuery,
    String? skuIlikeQuery,
    List<String>? categories,
    List<String>? metals,
    List<String>? sizes,
    List<String>? inserts,
    List<String>? finenessTokens,
    int? minDiscountPercent,
    Set<String> ringSubtypes = const {},
    Set<String> earringSubtypes = const {},
    List<String> categoryIlikePatterns = const [],
    List<String> metalIlikePatterns = const [],
    List<String> insertIlikePatterns = const [],
    int? minSalePriceKrw,
    int? maxSalePriceKrw,
    double? minWeightGrams,
    double? maxWeightGrams,
  });

  /// Постраничный список для админки (все статусы, без витринного RLS-фильтра active).
  Future<List<ProductItem>> getProductsAdminPagedQuery({
    required int offset,
    int limit = 40,
  });

  /// Точечная загрузка карточек по id (избранное, deeplink).
  Future<List<ProductItem>> getProductsByIds(
    List<String> ids, {
    bool activeOnly = true,
  });

  /// Чтение обращений. Только [UserRole.admin] на облаке (RLS SELECT).
  Future<List<FeedbackItem>> getFeedback(UserRole actorRole);

  /// Отправка обращения клиентом/гостем — без авторизации (insert-only).
  Future<void> insertFeedback(FeedbackItem feedback);

  /// Картотека продавцов (промокоды). Только [UserRole.admin].
  Future<List<SellerItem>> getSellers(UserRole actorRole);

  /// Создание/обновление продавца (`upsert_seller_by_admin`, SECURITY DEFINER).
  Future<void> upsertSellerByAdmin({
    required String promoCode,
    required String name,
    required bool isActive,
    double goldCommissionPercent = 0,
    double silverCommissionPercent = 0,
    double appGoldCommissionPercent = 0,
    double appSilverCommissionPercent = 0,
    double appGoldBuyerDiscountPercent = 0,
    double appSilverBuyerDiscountPercent = 0,
    String? loginPassword,
    bool resetPin = false,
    String? phone,
    String? messengerContact,
  });

  /// Активные продавцы для диалога входа (без паролей/PIN).
  Future<List<SellerLoginOption>> getActiveSellersForLogin();

  /// Вход или первичная настройка PIN (`seller_login_or_setup_pin`).
  Future<Map<String, dynamic>> sellerLoginOrSetupPin({
    required String promoCode,
    String? password,
    String? pin,
  });

  /// POS: привязка продавца к свежим строкам sales_history (окно 15 мин).
  Future<void> attachSellerToSales({
    required List<String> skus,
    required String sellerCode,
    required String sellerName,
  });

  /// Сводка зарплаты продавцов за период (KST, sold_date_kst).
  Future<List<Map<String, dynamic>>> fetchSellerPayrollSummary({
    required DateTime dateFrom,
    required DateTime dateTo,
  });

  /// Детализация продаж продавца за период.
  Future<List<Map<String, dynamic>>> fetchSellerSalesDetails({
    required String sellerCode,
    required DateTime dateFrom,
    required DateTime dateTo,
  });

  /// Личный кабинет: сводка зарплаты только для [promoCode] (RPC 055).
  Future<Map<String, dynamic>?> fetchMySellerPayrollSummary({
    required String promoCode,
    required DateTime dateFrom,
    required DateTime dateTo,
  });

  /// Личный кабинет: операции продавца за период (RPC 055).
  Future<List<Map<String, dynamic>>> fetchMySellerSalesDetails({
    required String promoCode,
    required DateTime dateFrom,
    required DateTime dateTo,
  });

  /// Заказы пользователя. На облаке: `WHERE user_id = :userId`.
  Future<List<OrderItem>> getOrders(String userId);

  /// Все заказы для админ-панели (`created_at` DESC).
  Future<List<OrderItem>> getAllOrders(UserRole actorRole);

  /// Онлайн-заказы для staff RPC (`get_online_orders_for_staff`).
  Future<List<OrderItem>> getOnlineOrdersForStaff();

  /// Счётчик неупакованных онлайн-заказов (staff RPC).
  Future<int> countUnpackedOnlineOrdersForStaff();

  /// Отметка упаковки (`set_online_order_packed`).
  Future<bool> setOnlineOrderPacked({
    required String orderId,
    required bool isPacked,
    required String packedBy,
  });

  /// Черновики Toss 24ч (`get_recent_toss_drafts_for_staff`).
  Future<List<StaffTossOrderDraft>> getRecentTossDraftsForStaff();

  /// Создание заказа после успешной оплаты.
  Future<void> createOrder(OrderItem order);

  Future<Map<String, dynamic>?> loadCartSnapshot();

  Future<void> saveCartSnapshot(Map<String, dynamic> snapshot);

  Future<List<String>> loadFavoriteIds();

  Future<void> saveFavoriteIds(List<String> ids);

  Future<Map<String, dynamic>?> loadProfileSession();

  Future<void> saveProfileSession(Map<String, dynamic> session);

  /// First Claim: владелец уже назначен на этом устройстве.
  Future<bool> isAdminDeviceClaimed();

  /// First Claim: сохранить хэш 4-значного PIN и поднять флаг claimed.
  Future<void> claimAdminDevicePin(String pin);

  /// Проверка локального PIN (после First Claim).
  Future<bool> verifyAdminPin(String pin);

  Future<IntegrationKeys> loadIntegrationKeys();

  Future<void> saveIntegrationKeys(IntegrationKeys keys);

  /// Точечная проверка «живого» наличия на складе (MSSQL через Supabase RPC).
  /// `true` — статус «В наличии»; `false` — продано/недоступно или ошибка моста.
  Future<bool> checkSkladAvailability(String sku);

  /// Бронирование SKU на время оплаты (`products.status = reserved` на сервере).
  /// Бронирование строки витрины по [products.id] (MSSQL Items.Id), не по SKU.
  Future<bool> reserveProductForCheckout(String productId);

  /// Отмена брони после ошибки/отмены Toss (возврат `active` в Supabase).
  Future<void> releaseProductCheckout(String productId);

  /// Подтверждение оплаты: перевод `reservation` → `paid` на сервере.
  Future<bool> confirmProductPaid(String productId);

  /// UUID текущего Supabase Auth пользователя или `null`.
  Future<String?> currentAuthUserId();

  /// Вход покупателя (anonymous auth) + загрузка `public.profiles`.
  Future<UserProfile> signInCustomerWithSupabase();

  /// Выход из Supabase Auth (покупатель).
  Future<void> signOutSupabaseAuth();

  /// Удаление аккаунта и персональных данных (RPC / локальная очистка).
  Future<void> deleteCustomerAccount();

  /// Текущая сессия — anonymous (до привязки Google/Apple).
  Future<bool> isCurrentAuthAnonymous();

  /// Link Identity: привязать OAuth к текущему UUID без смены `user.id`.
  Future<UserProfile> linkOAuthProvider(OAuthLinkProvider provider);

  /// Актуальный профиль из `profiles` для текущей сессии.
  Future<UserProfile?> refreshCustomerProfileFromCloud();

  /// `profiles.bonus_balance` для текущего auth user.
  Future<int> fetchBonusBalanceForCurrentUser();

  /// Серверная привязка промокода продавца (anti-abuse RPC).
  Future<SellerReferralApplyResult> applySellerReferralPromo(String promoCode);

  /// Код друга DJ-XXXXXXXX: +10 000 ₩ приглашённому до первой покупки.
  Future<UserReferralApplyResult> applyUserReferralCode(String code);

  /// Активный продавец по промокоду. Без сессии RPC привязки недоступен.
  Future<SellerItem?> findActiveSellerByPromoCode(String promoCode);

  /// Глобальные настройки welcome-акции (`app_settings`).
  Future<AppMarketingSettings> getAppMarketingSettings();

  /// Лимит списания бонусов и статистика акции «первые 50».
  Future<BonusAndPromoStats> getBonusAndPromoStats();

  /// Установки Google Play (`get_google_play_installs_stats`).
  Future<GooglePlayInstallsStats> fetchGooglePlayInstallsStats();

  /// Сводка онлайн-продаж за период KST (`get_online_sales_report_summary`).
  Future<OnlineSalesReportSummary> getOnlineSalesReportSummary({
    required DateTime dateFrom,
    required DateTime dateTo,
  });

  /// Строки онлайн-продаж за период (`list_online_sales_report`).
  Future<List<OnlineSalesReportLine>> listOnlineSalesReport({
    required DateTime dateFrom,
    required DateTime dateTo,
    String? sellerQuery,
    int limit = 200,
    int offset = 0,
  });

  /// Сохранение лимита бонусов и параметров акции (админ RPC).
  Future<bool> updateBonusAndPromoSettings({
    required double bonusCheckoutMaxPercent,
    required bool promoFirstSubscribersEnabled,
    required int promoFirstSubscribersLimit,
    required int promoFirstSubscribersAmount,
  });

  /// Активные баннеры витрины (`promo_banners`, RLS).
  Future<List<PromoBannerItem>> fetchActivePromoBanners();

  /// Все баннеры для админки (`list_all_promo_banners_for_admin`).
  Future<List<PromoBannerItem>> listAllPromoBannersForAdmin();

  Future<String> upsertPromoBanner(PromoBannerItem banner);

  Future<bool> deletePromoBanner(String id);

  /// Трансферы лома в пути на ICN (`scrap_metal_intakes`).
  Future<int> countPendingScrapIntakeTransfers();

  /// Флаг новогодней темы витрины (`app_settings.new_year_theme_enabled`).
  Future<bool> fetchNewYearThemeEnabled();

  /// Сохранение флага новогодней темы (RPC `set_new_year_theme_enabled`).
  Future<bool> setNewYearThemeEnabled(bool enabled);

  /// Полная выборка `products` для админ-рабочего стола (обход лимита PostgREST 1000).
  Future<List<Map<String, dynamic>>> fetchAllProductRowsForAdminCatalog();

  /// Витрина: RPC [CatalogFacetedRpc.getAdvancedFacetedProducts] (строки `products` as Map).
  Future<List<Map<String, dynamic>>> fetchFacetedProducts({
    List<String>? metalTags,
    List<String>? categoryTags,
    List<String>? advancedTags,
    double? minPrice,
    double? maxPrice,
    double goldGramPrice = 95000.0,
    double silverGramPrice = 3500.0,
    double? exactWeight,
    String? sizeQuery,
    String? skuQuery,
    String? storeLocation,
  });

  /// Приёмка черновиков: RPC [CatalogFacetedRpc.searchDraftProducts] (admin JWT).
  Future<List<Map<String, dynamic>>> searchDraftProducts(String query);

  /// Бейдж приёмки: непринятые черновики (`count_pending_draft_intake`).
  Future<int> countPendingDraftIntake();

  /// Сленг витрины из `public.jewelry_thesaurus.slang_word`.
  Future<List<String>> fetchJewelryThesaurusSlang();

  /// Legacy: активация одного черновика по sku (RPC ограничен одной строкой).
  Future<bool> activateDraftProductBySku(String sku);

  /// Активация одного черновика строго по `products.id`.
  Future<DraftActivateResult> activateDraftProductById({
    required String id,
    String? notes,
    String? storeLocation,
  });

  /// Массовая активация выбранных черновиков по списку id.
  Future<int> activateDraftProductsByIds(List<String> ids);

  /// Массовая активация всех черновиков (`stock_quantity = 0` → `1`).
  Future<int> activateAllDraftProducts();

  /// Удаление черновика приёмки (`delete_draft_product`, приоритет `id`).
  Future<DraftDeleteResult> deleteDraftProduct({
    String? id,
    required String sku,
  });

  /// Смена `store_location` у черновика (`NULL` = не выбран).
  Future<DraftStoreLocationResult> setDraftProductStoreLocation({
    required String id,
    String? storeLocation,
  });

  /// Полное обновление черновика (RPC `update_draft_product`).
  Future<DraftUpdateResult> updateDraftProduct(Map<String, dynamic> payload);

  Future<ScrapMetalUpsertResult> upsertScrapMetalIntake(
    Map<String, dynamic> payload,
  );

  Future<List<Map<String, dynamic>>> listScrapMetalIntakes({
    String? storeLocation,
    String? metal,
    String? status,
    DateTime? dateFrom,
    DateTime? dateTo,
  });

  Future<ScrapMetalWriteOffResult> writeOffScrapMetalIntakes({
    required List<String> ids,
    String? note,
  });

  Future<ScrapMetalDeleteResult> deleteScrapMetalIntake(String id);

  /// Остатки лома по пробам (`get_scrap_balances`). `branch`: null / ALL / ICN / ANS.
  Future<Map<String, dynamic>> getScrapBalances({String? branch});

  /// Списание веса (`write_off_scrap`). Не затрагивает кассу.
  Future<Map<String, dynamic>> writeOffScrap({
    required String branch,
    required String purity,
    required double weightG,
    String movementType = 'write_off',
    required String recipientOrReason,
    String? comment,
    String? sellerCode,
  });

  /// Журнал движений (`list_scrap_ledger`).
  Future<Map<String, dynamic>> listScrapLedger({
    String? branch,
    String? purity,
    String filter = 'all',
    String? dateFromKst,
    String? dateToKst,
    int limit = 50,
    int offset = 0,
  });

  /// Фото лома / квитанции → bucket `product-images`, папка `scrap-intake/`.
  Future<String?> uploadScrapMetalIntakePhoto({
    required Uint8List bytes,
    required String contentType,
  });

  /// Поштучное добавление: витрина (`stock_quantity = 1`) или черновик (`0`).
  Future<bool> insertManualProduct({
    required String sku,
    required String name,
    required String metalType,
    required double weightGrams,
    required int price,
    String? sizeInput,
    String gemInserts,
    String notes,
    String? productCategory,
    String? qrCodePayload,
    List<String> additionalImages,
    bool isDraft = false,
    String? manufacturer,
    String? storeLocation,
  });

  /// Ручное редактирование карточки на витрине (admin / RLS).
  Future<ManualProductUpdateOutcome> updateManualProduct({
    required String productId,
    required String sku,
    required String name,
    required String metalType,
    required double weightGrams,
    required int price,
    String? sizeInput,
    String gemInserts,
    String notes,
    String? productCategory,
    String? manufacturer,
    int? stockQuantity,
    String? storeLocation,
    bool writeStoreLocation = false,
  });

  /// Обновление поля `notes` по SKU (все строки с этим sku).
  Future<bool> updateProductNotesBySku(String sku, String notes);

  /// Обновление поля `notes` по уникальному `products.id`.
  Future<bool> updateProductNotesById(String id, String notes);

  /// Загрузка фото в Storage и запись в фиксированный слот `0..3` по `productId`.
  Future<String?> uploadProductGallerySlotImage({
    required String productId,
    required String sku,
    required int slotIndex,
    required Uint8List bytes,
    required String contentType,
  });

  /// Legacy-обёртка: первый свободный слот; предпочтительно передавать [productId].
  Future<String?> uploadProductAdditionalImage({
    required String sku,
    required Uint8List bytes,
    required String contentType,
    String? productId,
    int? slotIndex,
  });

  /// Админка: медиа и `gallery_slots` по выбранной строке `products.id`.
  Future<Map<String, dynamic>?> fetchProductMediaFieldsByProductId(
    String productId,
  );

  /// Админка: точечная догрузка `additional_images` / `image_url` по SKU.
  Future<Map<String, dynamic>?> fetchProductMediaFieldsBySku(String sku);

  /// Поиск галереи по SKU: плоский список URL + слоты свежей карточки.
  Future<ProductGallerySkuLookup> findProductGalleryLookupBySku(
    String sku, {
    Iterable<Map<String, dynamic>>? catalogRows,
  });

  /// Поиск URL галереи по артикулу (RPC, медиа по SKU, direct select; опц. кэш каталога).
  Future<List<String>> findProductImagesBySku(
    String sku, {
    Iterable<Map<String, dynamic>>? catalogRows,
  });

  /// Строка `products` для бирки: предпочтительно по `productId` (уникальный экземпляр).
  Future<Map<String, dynamic>?> fetchProductRowForLabel({
    String? productId,
    String? sku,
  });

  /// @nodoc предпочитайте [fetchProductRowForLabel] с `productId`.
  Future<Map<String, dynamic>?> fetchProductRowForLabelBySku(String sku);

  /// Активные позиции витрины для массовой печати бирок (`id`, `sku`, `store_location`), сортировка SKU.
  Future<List<Map<String, dynamic>>> listShowroomLabelPrintIndex({
    String? storeLocation,
  });

  /// Строки `products` для бирки по списку `id` (те же поля, что [fetchProductRowForLabel]).
  Future<List<Map<String, dynamic>>> fetchProductRowsForLabelByIds(
    List<String> productIds,
  );

  /// Админка: 4 фиксированных слота по `products.id` (RPC синхронизирует весь SKU).
  Future<bool> updateProductGallerySlotsByProductId({
    required String productId,
    required List<String?> gallerySlots,
  });

  /// Админка: замена галереи `additional_images` (+ синхрон `image_url`) по `products.id`.
  Future<bool> updateProductGalleryByProductId({
    required String productId,
    required List<String> additionalImages,
  });

  /// Безвозвратное удаление изделия (`delete_product_permanently`, 047).
  Future<ProductDeleteResult> deleteProductPermanently(String productId);

  /// Ручная продажа админом: `status = sold`, `stock_quantity = 0` (триггер → sales_history).
  Future<bool> markProductSoldByProductId(String productId);

  /// Мульти-позиционная POS-продажа (только RPC, `SECURITY DEFINER`).
  Future<AdminPosArchiveResult> archiveAdminPosSale({
    required List<Map<String, dynamic>> lines,
    required String sellerName,
    required String paymentMethod,
    String? sellerCode,
    Map<String, dynamic>? scrapTradeInPayload,
    int? tradeInNetCashDeltaKrw,
    int? tradeInScrapTotalKrw,
  });

  /// Бронь по предоплате (`create_reservation`).
  Future<Map<String, dynamic>> createReservation({
    required List<Map<String, dynamic>> lines,
    required int totalAmountKrw,
    required int depositKrw,
    required String paymentMethod,
    required String branch,
    required String sellerName,
    required String customerName,
    required String customerPhone,
    required DateTime expiresAt,
    String? sellerCode,
    String? comment,
  });

  /// Доплата или выкуп брони (`pay_reservation_balance`).
  Future<Map<String, dynamic>> payReservationBalance({
    required String reservationId,
    required int paymentAmountKrw,
    required String paymentMethod,
    required String branch,
    required String sellerName,
    String? sellerCode,
  });

  /// Отмена брони (`cancel_reservation`).
  Future<Map<String, dynamic>> cancelReservation({
    required String reservationId,
    required bool refundDeposit,
    String? refundMethod,
    String? branch,
    String? sellerName,
    String? sellerCode,
  });

  /// Список броней (`list_reservations`).
  Future<Map<String, dynamic>> listReservations({
    String filter = 'active',
    String? search,
    String? branch,
    int limit = 50,
    int offset = 0,
  });

  /// Бейдж активных броней, включая просроченные (`get_active_reservations_count`).
  Future<Map<String, dynamic>> getActiveReservationsCount({String? branch});

  /// Касса смены с залогами (`get_shift_cash_summary`).
  Future<Map<String, dynamic>> getShiftCashSummary({
    required String dateFrom,
    required String dateTo,
    String branch = 'ALL',
    String? sellerName,
  });

  /// POS: карточка товара по `qr_code_payload`.
  Future<Map<String, dynamic>?> fetchProductByQrPayload(String qrPayload);

  /// POS: продажа по QR + премия продавца.
  Future<Map<String, dynamic>> processPosQrSale({
    required String qrPayload,
    required String sellerCode,
    required int discountPercent,
    required int deliveryFeeKrw,
    required int saleTotalKrw,
  });

  Future<Map<String, dynamic>> initiateProductTransfer({
    required String qrPayload,
    required String sellerCode,
    required String toLocation,
  });

  Future<Map<String, dynamic>> completeProductTransfer({
    required String qrPayload,
    required String receiverCode,
  });

  /// Смена: `staff_shifts.status` = «На работе» (Realtime для админки).
  Future<String?> startStaffShift(String staffCode);

  /// Смена: статус «Ушла».
  Future<bool> endStaffShift(String shiftId);

  /// Kill-switch: код в `public.sellers.promo_code` и `is_active = true`.
  Future<bool> isSellerStaffActive(String staffCode);

  /// Подсказка домашнего филиала продавца (`home_store_location` или эвристика по имени).
  Future<String> resolveSellerHomeShiftStore(String staffCode);

  /// Входящие трансферы в магазин (`product_transfers`, статус «в пути»).
  Future<List<Map<String, dynamic>>> fetchInboundProductTransfers(String toStore);

  /// Архив продаж: RPC [CatalogFacetedRpc.searchSoldProducts] (фильтры на сервере).
  Future<List<Map<String, dynamic>>> searchSoldProducts({
    String? sku,
    double? weight,
    int? daysLimit,
    DateTime? dateFrom,
    DateTime? dateTo,
  });

  /// Возврат на витрину: RPC `process_product_return_manual` (сторно + active).
  Future<Map<String, dynamic>> processProductReturn(String sku);

  Future<Map<String, dynamic>> createProductTransferById({
    required String productId,
    required String toStore,
    required String senderCode,
    String? notes,
  });

  Future<Map<String, dynamic>> completeProductTransferById({
    required String transferId,
    required String receiverCode,
  });

  Future<Map<String, dynamic>> cancelProductTransferById({
    required String transferId,
    required String actorCode,
  });

  Future<List<Map<String, dynamic>>> listProductTransfers({
    String? status,
    String? store,
  });

  /// Число трансферов «в пути» (`status = in_transit`), опционально входящих в [storeFilter].
  Future<int> countProductTransfersInTransit({String? storeFilter});

  Future<Map<String, dynamic>> sendDraftsBatchToAnsan({
    required String actorCode,
  });

  Future<Map<String, dynamic>> sendDraftsToAnsanByIds({
    required String actorCode,
    required List<String> productIds,
  });

  Future<Map<String, dynamic>> initiateScrapTransfer({
    required String intakeId,
    required String toStore,
    required String senderCode,
  });

  Future<Map<String, dynamic>> completeScrapTransfer({
    required String intakeId,
    required String receiverCode,
  });

  Future<Map<String, dynamic>> initiateScrapTransferBatch({
    required List<String> intakeIds,
    required String initiatedBy,
  });

  Future<Map<String, dynamic>> completeScrapTransferBatch({
    required List<String> intakeIds,
    required String receivedBy,
  });

  Future<Map<String, dynamic>> cancelScrapTransfer({required String intakeId});

  /// Строка витрины для POS/QR: id, qr payload или SKU.
  Future<Map<String, dynamic>?> fetchProductRowForPosLookup(String payload);

  Future<List<Map<String, dynamic>>> listPosUserCartItems();

  Future<void> upsertPosUserCartItem({
    required String productId,
    required int discountPercent,
    required int sortOrder,
  });

  Future<void> removePosUserCartItem(String productId);

  Future<void> updatePosUserCartItemDiscount({
    required String productId,
    required int discountPercent,
  });

  Future<void> clearPosUserCartRemote();

  Future<Map<String, dynamic>?> fetchActiveInventorySession();

  Future<String?> startInventorySession({
    required String branchScope,
    required String starterName,
  });

  Future<Map<String, dynamic>> recordInventoryScan({
    required String sessionId,
    required String rawPayload,
    required String scannerName,
  });

  Future<Map<String, dynamic>> completeInventorySession(String sessionId);

  Future<Map<String, dynamic>> cancelInventorySession(String sessionId);

  Future<List<Map<String, dynamic>>> listCompletedInventorySessions({
    int limit = 40,
  });

  Future<List<Map<String, dynamic>>> listInventorySessionScans(String sessionId);
}

/// Облачное хранилище: Supabase (read/write по RLS и RPC).
class CloudDatabaseService implements DatabaseService {
  CloudDatabaseService({
    this.supabaseUrl = SupabaseConfig.projectUrl,
    this.anonKey = SupabaseConfig.anonKey,
    this.firebaseProjectId = 'dr-jewelry',
  });

  final String supabaseUrl;
  final String anonKey;
  final String firebaseProjectId;

  SupabaseClient get _supabaseClient => Supabase.instance.client;

  static List<String> _rpcTagArray(List<String>? tags) {
    if (tags == null || tags.isEmpty) return const [];
    return tags
        .map((t) => t.trim())
        .where((t) => t.isNotEmpty)
        .toList();
  }

  static List<Map<String, dynamic>> _mapRpcRows(dynamic response) {
    if (response is! List) return const [];
    final rows = <Map<String, dynamic>>[];
    for (final item in response) {
      if (item is Map) {
        rows.add(Map<String, dynamic>.from(item));
      }
    }
    return rows;
  }

  void _assertAdminRead(UserRole actorRole, {required String action}) {
    if (actorRole != UserRole.admin) {
      throw SecurityException(
        'Отказано в $action: чтение разрешено только UserRole.admin',
      );
    }
  }

  static List<dynamic> _parseAvailableSizesField(Object? raw) {
    if (raw == null) return const <dynamic>[];
    if (raw is List) return raw;
    if (raw is String) {
      final trimmed = raw.trim();
      if (trimmed.isEmpty) return const <dynamic>[];
      try {
        final decoded = jsonDecode(trimmed);
        if (decoded is List) return decoded;
      } catch (_) {
        return const <dynamic>[];
      }
    }
    return const <dynamic>[];
  }

  /// Строка Supabase (snake_case) → JSON для [ProductItem.fromJson].
  ///
  /// Складской sync часто оставляет [metal], [insert], [category] пустыми — без
  /// дефолтов [ProductItem.fromJson] падает и [getProducts] возвращал [] целиком.
  static Map<String, dynamic> productRowToClientJson(Map<String, dynamic> row) =>
      _productRowToClientJson(row);

  static Map<String, dynamic> _productRowGalleryJsonFields(
    Map<String, dynamic> row,
  ) {
    final galleryUrls = productGalleryImageUrls(row);
    if (galleryUrls.isEmpty) {
      return {'imageUrl': null, 'images': const <String>[]};
    }
    return {
      'imageUrl': galleryUrls.first,
      'images': galleryUrls,
    };
  }

  static Map<String, dynamic> _productRowToClientJson(
    Map<String, dynamic> row,
  ) {
    final salePrice = (row['sale_price'] as num?)?.toInt() ?? 0;
    final oldPrice = (row['old_price'] as num?)?.toInt() ?? salePrice;
    return {
      'id': row['id']?.toString() ?? '',
      'sku': row['sku']?.toString() ?? '',
      'stockQuantity': (row['stock_quantity'] as num?)?.toInt() ?? 0,
      'name': row['name'] is Map ? row['name'] : <String, String>{},
      'description':
          row['description'] is Map ? row['description'] : <String, String>{},
      'metal': (row['metal'] as String?)?.trim() ?? '',
      'salePrice': salePrice,
      'oldPrice': oldPrice,
      'discountPercent': (row['discount_percent'] as num?)?.toInt() ?? 0,
      'category': (row['category'] as String?)?.trim() ?? '',
      'insert': (row['insert'] as String?)?.trim() ?? '',
      'notes': (row['notes'] as String?)?.trim(),
      'iconIndex': (row['icon_index'] as num?)?.toInt() ?? 0,
      'availableSizes': _parseAvailableSizesField(row['available_sizes']),
      'sizeText': (row['size_text'] as String?)?.trim(),
      ..._productRowGalleryJsonFields(row),
      'weightGrams': (row['weight_grams'] as num?)?.toDouble(),
      'catalogStatus': (row['status'] as String?)?.trim() ?? 'active',
    };
  }

  Future<List<ProductItem>> _readCloudProductCache() async {
    final raw = (await _localPrefs()).getString(DatabaseCollections.products);
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .whereType<Map>()
        .map((item) => ProductItem.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  Future<void> _writeCloudProductCache(List<ProductItem> products) async {
    final prefs = await _localPrefs();
    await prefs.setString(
      DatabaseCollections.products,
      jsonEncode(products.map((item) => item.toJson()).toList()),
    );
  }

  List<ProductItem> _mapProductRows(List<dynamic> rows) {
    final products = <ProductItem>[];
    for (final dynamic row in rows) {
      if (row is! Map) continue;
      try {
        products.add(
          ProductItem.fromJson(
            _productRowToClientJson(Map<String, dynamic>.from(row)),
          ),
        );
      } catch (error, stackTrace) {
        debugPrint(
          'CloudDatabaseService: skip row ${row['id']}: $error',
        );
        debugPrint('$stackTrace');
      }
    }
    return products;
  }

  String _catalogSizeToken(double size) {
    final tenths = (size * 10).round() / 10;
    if ((tenths - tenths.round()).abs() < 0.001) {
      return tenths.round().toString();
    }
    return tenths.toStringAsFixed(1);
  }

  PostgrestFilterBuilder<T> _applyAdvancedCatalogFilters<T>(
    PostgrestFilterBuilder<T> query, {
    String? searchQuery,
    String? skuIlikeQuery,
    List<String>? categories,
    List<String>? metals,
    List<String>? sizes,
    List<String>? inserts,
    List<String>? finenessTokens,
    int? minDiscountPercent,
    Set<String> ringSubtypes = const {},
    Set<String> earringSubtypes = const {},
    List<String> categoryIlikePatterns = const [],
    List<String> metalIlikePatterns = const [],
    List<String> insertIlikePatterns = const [],
    int? minSalePriceKrw,
    int? maxSalePriceKrw,
    double? minWeightGrams,
    double? maxWeightGrams,
  }) {
    var filtered = query.eq('status', 'active').gt('stock_quantity', 0);

    if (minDiscountPercent != null && minDiscountPercent > 0) {
      filtered = filtered.gt('discount_percent', minDiscountPercent - 1);
    }

    if (insertIlikePatterns.isNotEmpty) {
      final orParts = <String>[];
      for (final pattern in insertIlikePatterns) {
        final escaped = pattern.replaceAll(',', r'\,');
        orParts.add('insert.ilike.$escaped');
      }
      filtered = filtered.or(orParts.join(','));
    } else {
      final insertList =
          inserts?.map((i) => i.trim()).where((i) => i.isNotEmpty).toList();
      if (insertList != null && insertList.isNotEmpty) {
        final orParts = <String>[];
        for (final token in insertList) {
          final escaped = token.replaceAll(',', r'\,');
          orParts.add('insert.ilike.%$escaped%');
        }
        filtered = filtered.or(orParts.join(','));
      }
    }

    final priceMin = minSalePriceKrw;
    if (priceMin != null &&
        priceMin > CatalogDesktopFilterBounds.priceMinKrw) {
      filtered = filtered.gte('sale_price', priceMin);
    }
    final priceMax = maxSalePriceKrw;
    if (priceMax != null &&
        priceMax < CatalogDesktopFilterBounds.priceMaxKrw) {
      filtered = filtered.lte('sale_price', priceMax);
    }

    final wMin = minWeightGrams;
    if (wMin != null &&
        wMin > CatalogDesktopFilterBounds.weightMinGrams) {
      filtered = filtered.gte('weight_grams', wMin);
    }
    final wMax = maxWeightGrams;
    if (wMax != null &&
        wMax < CatalogDesktopFilterBounds.weightMaxGrams) {
      filtered = filtered.lte('weight_grams', wMax);
    }

    final skuQ = skuIlikeQuery?.trim();
    if (skuQ != null && skuQ.isNotEmpty) {
      final escaped = skuQ.replaceAll(',', r'\,');
      filtered = filtered.ilike('sku', '%$escaped%');
    } else {
      final q = searchQuery?.trim();
      if (q != null && q.isNotEmpty) {
        final escaped = q.replaceAll(',', r'\,');
        final pattern = '%$escaped%';
        filtered = filtered.or(
          'sku.ilike.$pattern,'
          'category.ilike.$pattern,'
          'metal.ilike.$pattern,'
          'insert.ilike.$pattern,'
          'name->>ru.ilike.$pattern,'
          'name->>ko.ilike.$pattern,'
          'name->>en.ilike.$pattern',
        );
      }
    }

    final finenessList = finenessTokens
        ?.map((t) => t.trim())
        .where((t) => t.isNotEmpty)
        .toList();
    if (finenessList != null && finenessList.isNotEmpty) {
      final parts = <String>[];
      for (final token in finenessList) {
        final escaped = token.replaceAll(',', r'\,');
        parts.add('metal.ilike.%$escaped%');
        parts.add('sku.ilike.%$escaped%');
      }
      filtered = filtered.or(parts.join(','));
    }

    final sizeList =
        sizes?.map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
    if (sizeList != null && sizeList.isNotEmpty) {
      final numericSizes = sizeList
          .map((s) => double.tryParse(s.replaceAll(',', '.')))
          .whereType<double>()
          .toList();
      if (numericSizes.isNotEmpty) {
        final sizeOrParts = <String>[];
        for (final n in numericSizes) {
          final token = _catalogSizeToken(n);
          sizeOrParts.add('available_sizes.cs."[$token]"');
          sizeOrParts.add('size_value.eq.$token');
        }
        if (numericSizes.length == 1) {
          final token = _catalogSizeToken(numericSizes.first);
          filtered = filtered.or(
            'available_sizes.cs."[$token]",size_value.eq.$token',
          );
        } else {
          filtered = filtered.or(sizeOrParts.join(','));
        }
      }
    }

    if (categoryIlikePatterns.isNotEmpty) {
      final ringsStrictFilter = categories != null &&
          categories.any((c) => c.trim() == CatalogCategories.rings);
      final pendantsStrictFilter = categories != null &&
          categories.any((c) => c.trim() == CatalogCategories.pendants);
      final chainsStrictFilter = categories != null &&
          categories.any((c) => c.trim() == CatalogCategories.chains);
      final orParts = <String>[];
      for (final pattern in categoryIlikePatterns) {
        final escaped = pattern.replaceAll(',', r'\,');
        orParts.add('category.ilike.$escaped');
        if (ringsStrictFilter) {
          final namePrefix = categoryIlikePatternToNamePrefix(pattern);
          if (namePrefix != null) {
            final escapedPrefix = namePrefix.replaceAll(',', r'\,');
            orParts.add('name->>ru.ilike.$escapedPrefix');
            orParts.add('name->>ko.ilike.$escapedPrefix');
          }
        } else if (!pendantsStrictFilter) {
          orParts.add('name->>ru.ilike.$escaped');
          orParts.add('name->>ko.ilike.$escaped');
        }
      }
      if (pendantsStrictFilter) {
        for (final prefix in catalogPendantsNamePrefixPatterns) {
          final escapedPrefix = prefix.replaceAll(',', r'\,');
          orParts.add('name->>ru.ilike.$escapedPrefix');
          orParts.add('name->>ko.ilike.$escapedPrefix');
        }
      }
      filtered = filtered.or(orParts.join(','));
      if (ringsStrictFilter) {
        for (final pattern in catalogRingsExclusionCategoryIlikePatterns) {
          final escaped = pattern.replaceAll(',', r'\,');
          filtered = filtered.not('category', 'ilike', escaped);
        }
      }
      if (pendantsStrictFilter) {
        for (final pattern in catalogPendantsExclusionCategoryIlikePatterns) {
          final escaped = pattern.replaceAll(',', r'\,');
          filtered = filtered.not('category', 'ilike', escaped);
        }
        filtered = filtered
            .not('name->>ru', 'ilike', '%крест%')
            .not('name->>ko', 'ilike', '%십자가%');
      }
      if (chainsStrictFilter) {
        filtered = filtered
            .not('category', 'ilike', '%Браслет%')
            .not('name->>ru', 'ilike', '%браслет%')
            .not('name->>ko', 'ilike', '%팔찌%');
        final includeNecklaces = categories != null &&
            categories.any((c) => c.trim() == CatalogCategories.necklaces);
        if (!includeNecklaces) {
          filtered = filtered.not('category', 'ilike', '%Колье%');
        }
      }
    }

    if (metalIlikePatterns.isNotEmpty) {
      final orParts = <String>[];
      for (final p in metalIlikePatterns) {
        final escaped = p.replaceAll(',', r'\,');
        orParts.add('metal.ilike.$escaped');
        orParts.add('metal_type.ilike.$escaped');
      }
      filtered = filtered.or(orParts.join(','));
    }

    final ringCategoryOnly = categories != null &&
        categories.length == 1 &&
        categories.any((c) => c.trim() == CatalogCategories.rings);
    final earringCategoryOnly = categories != null &&
        categories.length == 1 &&
        categories.any((c) => c.trim() == CatalogCategories.earrings);

    final ringSubtypeFilter = ringSubtypePassOrFilter(
      ringSubtypes,
      allowNonRingPassThrough: !ringCategoryOnly,
    );
    if (ringSubtypeFilter != null) {
      filtered = filtered.or(ringSubtypeFilter);
    }
    final earringSubtypeFilter = earringSubtypePassOrFilter(
      earringSubtypes,
      allowNonEarringPassThrough: !earringCategoryOnly,
    );
    if (earringSubtypeFilter != null) {
      filtered = filtered.or(earringSubtypeFilter);
    }

    return filtered;
  }

  @override
  Future<List<ProductItem>> getProductsAdvancedQuery({
    required int offset,
    int limit = 40,
    String? searchQuery,
    String? skuIlikeQuery,
    List<String>? categories,
    List<String>? metals,
    List<String>? sizes,
    List<String>? inserts,
    List<String>? finenessTokens,
    int? minDiscountPercent,
    bool orderIdDescending = false,
    bool? orderSalePriceAscending,
    Set<String> ringSubtypes = const {},
    Set<String> earringSubtypes = const {},
    List<String> categoryIlikePatterns = const [],
    List<String> metalIlikePatterns = const [],
    List<String> insertIlikePatterns = const [],
    int? minSalePriceKrw,
    int? maxSalePriceKrw,
    double? minWeightGrams,
    double? maxWeightGrams,
  }) async {
    try {
      final from = offset;
      final to = offset + limit - 1;
      var query = _supabaseClient.from('products').select();
      query = _applyAdvancedCatalogFilters(
        query,
        searchQuery: searchQuery,
        skuIlikeQuery: skuIlikeQuery,
        categories: categories,
        metals: metals,
        sizes: sizes,
        inserts: inserts,
        finenessTokens: finenessTokens,
        minDiscountPercent: minDiscountPercent,
        ringSubtypes: ringSubtypes,
        earringSubtypes: earringSubtypes,
        categoryIlikePatterns: categoryIlikePatterns,
        metalIlikePatterns: metalIlikePatterns,
        insertIlikePatterns: insertIlikePatterns,
        minSalePriceKrw: minSalePriceKrw,
        maxSalePriceKrw: maxSalePriceKrw,
        minWeightGrams: minWeightGrams,
        maxWeightGrams: maxWeightGrams,
      );
      final PostgrestTransformBuilder<PostgrestList> ordered;
      if (orderSalePriceAscending == true) {
        ordered = query.order('sale_price', ascending: true);
      } else if (orderSalePriceAscending == false) {
        ordered = query.order('sale_price', ascending: false);
      } else {
        ordered = query.order('id', ascending: !orderIdDescending);
      }
      final rows = await ordered.range(from, to);
      return _mapProductRows(rows);
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.getProductsAdvancedQuery failed: $error');
      debugPrint('$stackTrace');
      return [];
    }
  }

  @override
  Future<int> countActiveCatalogProducts({
    String? searchQuery,
    String? skuIlikeQuery,
    List<String>? categories,
    List<String>? metals,
    List<String>? sizes,
    List<String>? inserts,
    List<String>? finenessTokens,
    int? minDiscountPercent,
    Set<String> ringSubtypes = const {},
    Set<String> earringSubtypes = const {},
    List<String> categoryIlikePatterns = const [],
    List<String> metalIlikePatterns = const [],
    List<String> insertIlikePatterns = const [],
    int? minSalePriceKrw,
    int? maxSalePriceKrw,
    double? minWeightGrams,
    double? maxWeightGrams,
  }) async {
    try {
      var query = _supabaseClient.from('products').count();
      query = _applyAdvancedCatalogFilters(
        query,
        searchQuery: searchQuery,
        skuIlikeQuery: skuIlikeQuery,
        categories: categories,
        metals: metals,
        sizes: sizes,
        inserts: inserts,
        finenessTokens: finenessTokens,
        minDiscountPercent: minDiscountPercent,
        ringSubtypes: ringSubtypes,
        earringSubtypes: earringSubtypes,
        categoryIlikePatterns: categoryIlikePatterns,
        metalIlikePatterns: metalIlikePatterns,
        insertIlikePatterns: insertIlikePatterns,
        minSalePriceKrw: minSalePriceKrw,
        maxSalePriceKrw: maxSalePriceKrw,
        minWeightGrams: minWeightGrams,
        maxWeightGrams: maxWeightGrams,
      );
      return await query;
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.countActiveCatalogProducts failed: $error');
      debugPrint('$stackTrace');
      return 0;
    }
  }

  @override
  Future<List<ProductItem>> getProductsAdminPagedQuery({
    required int offset,
    int limit = 40,
  }) async {
    try {
      final from = offset;
      final to = offset + limit - 1;
      final rows = await _supabaseClient
          .from('products')
          .select()
          .order('id', ascending: true)
          .range(from, to);
      return _mapProductRows(rows);
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.getProductsAdminPagedQuery failed: $error');
      debugPrint('$stackTrace');
      return [];
    }
  }

  @override
  Future<List<ProductItem>> getProductsByIds(
    List<String> ids, {
    bool activeOnly = true,
  }) async {
    final unique =
        ids.map((e) => e.trim()).where((e) => e.isNotEmpty).toSet().toList();
    if (unique.isEmpty) return [];

    try {
      const chunkSize = 200;
      final results = <ProductItem>[];
      for (var i = 0; i < unique.length; i += chunkSize) {
        final chunk = unique.sublist(
          i,
          i + chunkSize > unique.length ? unique.length : i + chunkSize,
        );
        var query = _supabaseClient.from('products').select().inFilter('id', chunk);
        if (activeOnly) {
          query = query.eq('status', 'active');
        }
        final rows = await query;
        results.addAll(_mapProductRows(rows));
      }
      results.sort((a, b) => a.id.compareTo(b.id));
      return results;
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.getProductsByIds failed: $error');
      debugPrint('$stackTrace');
      return [];
    }
  }

  @override
  Future<List<ProductItem>> getProducts() async {
    try {
      final rows = await _supabaseClient
          .from('products')
          .select()
          .range(0, 4999);
      final products = _mapProductRows(rows);
      if (products.isNotEmpty) {
        await _writeCloudProductCache(products);
      }
      return products;
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.getProducts failed: $error');
      debugPrint('$stackTrace');
      return _readCloudProductCache();
    }
  }

  @override
  Future<List<FeedbackItem>> getFeedback(UserRole actorRole) async {
    // MVP: инбокс на устройстве (как Local), пока нет Supabase `feedback`.
    // TODO: для admin — SELECT из Supabase с RLS admin-only.
    final raw = (await _localPrefs()).getString(DatabaseCollections.feedback);
    if (raw == null || raw.isEmpty) return [];

    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .whereType<Map>()
        .map((item) => FeedbackItem.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  @override
  Future<void> insertFeedback(FeedbackItem feedback) async {
    final messages = await getFeedback(UserRole.guest);
    messages.removeWhere((existing) => existing.id == feedback.id);
    messages.insert(0, feedback);
    await _writeCloudFeedback(messages);
  }

  static SellerItem _sellerRowToItem(Map<String, dynamic> row) {
    final createdRaw = row['created_at'];
    DateTime createdAt;
    if (createdRaw is String) {
      createdAt = DateTime.parse(createdRaw);
    } else if (createdRaw is DateTime) {
      createdAt = createdRaw;
    } else {
      createdAt = DateTime.now();
    }
    return SellerItem(
      promoCode: SellerItem.normalizePromoCode(row['promo_code'] as String),
      name: (row['name'] as String).trim(),
      isActive: row['is_active'] as bool? ?? true,
      buyerBonusKrw: (row['buyer_bonus_krw'] as num?)?.toInt() ?? 0,
      buyerBonusPercent: (row['buyer_bonus_percent'] as num?)?.toInt() ?? 0,
      goldCommissionPercent:
          (row['gold_commission_percent'] as num?)?.toDouble() ?? 0,
      silverCommissionPercent:
          (row['silver_commission_percent'] as num?)?.toDouble() ?? 0,
      appGoldCommissionPercent:
          (row['app_gold_commission_percent'] as num?)?.toDouble() ?? 0,
      appSilverCommissionPercent:
          (row['app_silver_commission_percent'] as num?)?.toDouble() ?? 0,
      appGoldBuyerDiscountPercent:
          (row['app_gold_buyer_discount_percent'] as num?)?.toDouble() ?? 0,
      appSilverBuyerDiscountPercent:
          (row['app_silver_buyer_discount_percent'] as num?)?.toDouble() ?? 0,
      phone: row['phone']?.toString(),
      messengerContact: row['messenger_contact']?.toString(),
      createdAt: createdAt,
    );
  }

  Future<List<SellerItem>> _readCloudSellersCache() async {
    final raw = (await _localPrefs()).getString(DatabaseCollections.sellers);
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .whereType<Map>()
        .map((item) => SellerItem.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  Future<void> _writeCloudSellersCache(List<SellerItem> sellers) async {
    final prefs = await _localPrefs();
    await prefs.setString(
      DatabaseCollections.sellers,
      jsonEncode(sellers.map((item) => item.toJson()).toList()),
    );
  }

  @override
  Future<List<SellerItem>> getSellers(UserRole actorRole) async {
    _assertAdminRead(actorRole, action: 'getSellers');
    try {
      final rows = await _supabaseClient
          .from('sellers')
          .select()
          .order('created_at', ascending: false);
      final sellers = rows
          .map((row) => Map<String, dynamic>.from(row))
          .map(_sellerRowToItem)
          .toList();
      await _writeCloudSellersCache(sellers);
      return sellers;
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.getSellers failed: $error');
      debugPrint('$stackTrace');
      return _readCloudSellersCache();
    }
  }

  @override
  Future<List<SellerLoginOption>> getActiveSellersForLogin() async {
    try {
      final response = await _supabaseClient.rpc(
        SellerAdminRpc.getActiveSellersForLogin,
      );
      if (response is! List) return const [];
      final rows = <SellerLoginOption>[];
      for (final item in response) {
        if (item is Map) {
          rows.add(SellerLoginOption.fromJson(Map<String, dynamic>.from(item)));
        }
      }
      rows.sort((a, b) => a.name.compareTo(b.name));
      return rows;
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.getActiveSellersForLogin failed: $error');
      debugPrint('$stackTrace');
      return const [];
    }
  }

  @override
  Future<Map<String, dynamic>> sellerLoginOrSetupPin({
    required String promoCode,
    String? password,
    String? pin,
  }) async {
    final code = promoCode.trim().toUpperCase();
    try {
      final result = await _supabaseClient.rpc(
        SellerAdminRpc.sellerLoginOrSetupPin,
        params: {
          SellerAdminRpc.promoCodeParam: code,
          SellerAdminRpc.loginPasswordField: password?.trim(),
          SellerAdminRpc.loginPinField: pin?.trim(),
        },
      );
      if (result is Map) {
        return Map<String, dynamic>.from(result);
      }
      return {'ok': result == true};
    } on PostgrestException catch (error) {
      final msg = error.message.trim();
      throw StateError(
        msg.isEmpty ? 'Ошибка входа продавца' : msg,
      );
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.sellerLoginOrSetupPin failed: $error');
      debugPrint('$stackTrace');
      rethrow;
    }
  }

  @override
  Future<void> upsertSellerByAdmin({
    required String promoCode,
    required String name,
    required bool isActive,
    double goldCommissionPercent = 0,
    double silverCommissionPercent = 0,
    double appGoldCommissionPercent = 0,
    double appSilverCommissionPercent = 0,
    double appGoldBuyerDiscountPercent = 0,
    double appSilverBuyerDiscountPercent = 0,
    String? loginPassword,
    bool resetPin = false,
    String? phone,
    String? messengerContact,
  }) async {
    final code = SellerItem.normalizePromoCode(promoCode);
    final trimmedName = name.trim();
    if (code.isEmpty || trimmedName.isEmpty) {
      throw StateError('Укажите имя и код сотрудника');
    }
    bool rateOk(double v) => v >= 0 && v <= 100;
    if (!rateOk(goldCommissionPercent) ||
        !rateOk(silverCommissionPercent) ||
        !rateOk(appGoldCommissionPercent) ||
        !rateOk(appSilverCommissionPercent) ||
        !rateOk(appGoldBuyerDiscountPercent) ||
        !rateOk(appSilverBuyerDiscountPercent)) {
      throw StateError('Проценты должны быть от 0 до 100');
    }
    try {
      final pwd = loginPassword?.trim();
      final params = <String, dynamic>{
        SellerAdminRpc.promoCodeParam: code,
        SellerAdminRpc.nameParam: trimmedName,
        SellerAdminRpc.isActiveParam: isActive,
        SellerAdminRpc.goldCommissionPercentParam: goldCommissionPercent,
        SellerAdminRpc.silverCommissionPercentParam: silverCommissionPercent,
        SellerAdminRpc.appGoldCommissionPercentParam: appGoldCommissionPercent,
        SellerAdminRpc.appSilverCommissionPercentParam:
            appSilverCommissionPercent,
        SellerAdminRpc.appGoldBuyerDiscountPercentParam:
            appGoldBuyerDiscountPercent,
        SellerAdminRpc.appSilverBuyerDiscountPercentParam:
            appSilverBuyerDiscountPercent,
        SellerAdminRpc.resetPinParam: resetPin,
        SellerAdminRpc.phoneParam: phone?.trim(),
        SellerAdminRpc.messengerContactParam: messengerContact?.trim(),
      };
      if (pwd != null && pwd.isNotEmpty) {
        params[SellerAdminRpc.loginPasswordParam] = pwd;
      }
      final result = await _supabaseClient.rpc(
        SellerAdminRpc.upsertSellerByAdmin,
        params: params,
      );
      final ok = result == true ||
          (result is Map && (result['ok'] == true || result['success'] == true));
      if (!ok) {
        throw StateError('Сервер не подтвердил сохранение');
      }
      try {
        await getSellers(UserRole.admin);
      } catch (_) {}
    } on PostgrestException catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.upsertSellerByAdmin failed: $error');
      debugPrint('$stackTrace');
      final detail = error.message.trim();
      throw StateError(detail.isEmpty ? 'Ошибка сохранения на сервере' : detail);
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.upsertSellerByAdmin failed: $error');
      debugPrint('$stackTrace');
      rethrow;
    }
  }

  static String _payrollDateOnly(DateTime value) {
    final y = value.year.toString().padLeft(4, '0');
    final m = value.month.toString().padLeft(2, '0');
    final d = value.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  @override
  Future<void> attachSellerToSales({
    required List<String> skus,
    required String sellerCode,
    required String sellerName,
  }) async {
    final codes = skus
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toSet()
        .toList(growable: false);
    if (codes.isEmpty) return;
    final code = SellerItem.normalizePromoCode(sellerCode);
    if (code.isEmpty) return;
    try {
      await _supabaseClient.rpc(
        SellerPayrollRpc.attachSellerToSales,
        params: {
          SellerPayrollRpc.skusParam: codes,
          SellerPayrollRpc.sellerCodeParam: code,
          SellerPayrollRpc.sellerNameParam: sellerName.trim(),
        },
      );
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.attachSellerToSales failed: $error');
      debugPrint('$stackTrace');
    }
  }

  @override
  Future<List<Map<String, dynamic>>> fetchSellerPayrollSummary({
    required DateTime dateFrom,
    required DateTime dateTo,
  }) async {
    try {
      final result = await _supabaseClient.rpc(
        SellerPayrollRpc.getSellerPayrollSummary,
        params: {
          SellerPayrollRpc.dateFromParam: _payrollDateOnly(dateFrom),
          SellerPayrollRpc.dateToParam: _payrollDateOnly(dateTo),
        },
      );
      if (result is! List) return const [];
      return result
          .map((row) => Map<String, dynamic>.from(row as Map))
          .toList(growable: false);
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.fetchSellerPayrollSummary failed: $error');
      debugPrint('$stackTrace');
      rethrow;
    }
  }

  @override
  Future<List<Map<String, dynamic>>> fetchSellerSalesDetails({
    required String sellerCode,
    required DateTime dateFrom,
    required DateTime dateTo,
  }) async {
    try {
      final result = await _supabaseClient.rpc(
        SellerPayrollRpc.getSellerSalesDetails,
        params: {
          SellerPayrollRpc.detailSellerCodeParam:
              SellerItem.normalizePromoCode(sellerCode),
          SellerPayrollRpc.dateFromParam: _payrollDateOnly(dateFrom),
          SellerPayrollRpc.dateToParam: _payrollDateOnly(dateTo),
        },
      );
      if (result is! List) return const [];
      return result
          .map((row) => Map<String, dynamic>.from(row as Map))
          .toList(growable: false);
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.fetchSellerSalesDetails failed: $error');
      debugPrint('$stackTrace');
      rethrow;
    }
  }

  @override
  Future<Map<String, dynamic>?> fetchMySellerPayrollSummary({
    required String promoCode,
    required DateTime dateFrom,
    required DateTime dateTo,
  }) async {
    final code = SellerItem.normalizePromoCode(promoCode);
    if (code.isEmpty) return null;
    try {
      final result = await _supabaseClient.rpc(
        SellerPayrollRpc.getMySellerPayrollSummary,
        params: {
          SellerPayrollRpc.myPromoCodeParam: code,
          SellerPayrollRpc.dateFromParam: _payrollDateOnly(dateFrom),
          SellerPayrollRpc.dateToParam: _payrollDateOnly(dateTo),
        },
      );
      if (result is List && result.isNotEmpty) {
        return Map<String, dynamic>.from(result.first as Map);
      }
      if (result is Map) {
        return Map<String, dynamic>.from(result);
      }
      return null;
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.fetchMySellerPayrollSummary failed: $error');
      debugPrint('$stackTrace');
      rethrow;
    }
  }

  @override
  Future<List<Map<String, dynamic>>> fetchMySellerSalesDetails({
    required String promoCode,
    required DateTime dateFrom,
    required DateTime dateTo,
  }) async {
    final code = SellerItem.normalizePromoCode(promoCode);
    if (code.isEmpty) return const [];
    try {
      final result = await _supabaseClient.rpc(
        SellerPayrollRpc.getMySellerSalesDetails,
        params: {
          SellerPayrollRpc.myPromoCodeParam: code,
          SellerPayrollRpc.dateFromParam: _payrollDateOnly(dateFrom),
          SellerPayrollRpc.dateToParam: _payrollDateOnly(dateTo),
        },
      );
      if (result is! List) return const [];
      return result
          .map((row) => Map<String, dynamic>.from(row as Map))
          .toList(growable: false);
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.fetchMySellerSalesDetails failed: $error');
      debugPrint('$stackTrace');
      rethrow;
    }
  }

  @override
  Future<List<OrderItem>> getOrders(String userId) async {
    if (userId.isEmpty) return [];
    try {
      final response = await _supabaseClient
          .from('orders')
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: false);
      return (response as List)
          .map(
            (row) => OrderItem.fromSupabase(
              Map<String, dynamic>.from(row as Map),
            ),
          )
          .toList();
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.getOrders failed: $error');
      debugPrint('$stackTrace');
      return [];
    }
  }

  @override
  Future<List<OrderItem>> getAllOrders(UserRole actorRole) async {
    _assertAdminRead(actorRole, action: 'getAllOrders');
    try {
      final response = await _supabaseClient.rpc(
        AdminOrdersRpc.getAllOrders,
        params: {AdminOrdersRpc.adminEmailParam: AdminOrdersRpc.adminEmail},
      );
      if (response is! List) return [];
      return response
          .map(
            (row) => OrderItem.fromSupabase(
              Map<String, dynamic>.from(row as Map),
            ),
          )
          .toList();
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.getAllOrders failed: $error');
      debugPrint('$stackTrace');
      return [];
    }
  }

  @override
  Future<List<OrderItem>> getOnlineOrdersForStaff() async {
    try {
      final response = await _supabaseClient.rpc(
        StaffOnlineOrdersRpc.getOnlineOrdersForStaff,
      );
      if (response is! List) return [];
      return response
          .map(
            (row) => OrderItem.fromSupabase(
              Map<String, dynamic>.from(row as Map),
            ),
          )
          .toList();
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.getOnlineOrdersForStaff failed: $error');
      debugPrint('$stackTrace');
      return [];
    }
  }

  @override
  Future<int> countUnpackedOnlineOrdersForStaff() async {
    final orders = await getOnlineOrdersForStaff();
    return orders.where((o) => !o.isPacked).length;
  }

  @override
  Future<bool> setOnlineOrderPacked({
    required String orderId,
    required bool isPacked,
    required String packedBy,
  }) async {
    try {
      final response = await _supabaseClient.rpc(
        StaffOnlineOrdersRpc.setOnlineOrderPacked,
        params: {
          StaffOnlineOrdersRpc.orderIdParam: orderId.trim(),
          StaffOnlineOrdersRpc.isPackedParam: isPacked,
          StaffOnlineOrdersRpc.packedByParam: packedBy.trim(),
        },
      );
      return response == true;
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.setOnlineOrderPacked failed: $error');
      debugPrint('$stackTrace');
      return false;
    }
  }

  @override
  Future<List<StaffTossOrderDraft>> getRecentTossDraftsForStaff() async {
    try {
      final response = await _supabaseClient.rpc(
        StaffOnlineOrdersRpc.getRecentTossDraftsForStaff,
      );
      if (response is! List) return [];
      return response
          .map(
            (row) => StaffTossOrderDraft.fromRpc(
              Map<String, dynamic>.from(row as Map),
            ),
          )
          .toList();
    } catch (error, stackTrace) {
      debugPrint(
        'CloudDatabaseService.getRecentTossDraftsForStaff failed: $error',
      );
      debugPrint('$stackTrace');
      return [];
    }
  }

  Map<String, dynamic> _orderInsertRow(OrderItem order, String userId) {
    return {
      'id': order.id,
      'user_id': userId,
      'product_name': order.productName,
      'amount': order.amount,
      'status': OrderItem.statusToSupabase(order.status),
      'customer_name': order.customerName,
      'shipping_postal_code': order.shippingPostalCode,
      'shipping_road_address': order.shippingRoadAddress,
      'shipping_detail_address': order.shippingDetailAddress,
      'recipient_name': order.recipientName,
      'recipient_phone': order.recipientPhone,
      if (order.sellerCode.isNotEmpty) 'seller_code': order.sellerCode,
      if (order.sellerName.isNotEmpty) 'seller_name': order.sellerName,
    };
  }

  @override
  Future<void> createOrder(OrderItem order) async {
    final userId = _supabaseClient.auth.currentUser?.id;
    if (userId == null) {
      throw StateError('createOrder: нет auth user для user_id');
    }
    try {
      await _supabaseClient.from('orders').insert(_orderInsertRow(order, userId));
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.createOrder failed: $error');
      debugPrint('$stackTrace');
      rethrow;
    }
  }

  @override
  Future<Map<String, dynamic>?> loadCartSnapshot() async {
    final raw = (await _localPrefs()).getString(DatabaseCollections.cart);
    if (raw == null || raw.isEmpty) return null;
    final decoded = jsonDecode(raw);
    if (decoded is! Map) return null;
    return Map<String, dynamic>.from(decoded);
  }

  @override
  Future<void> saveCartSnapshot(Map<String, dynamic> snapshot) async {
    final prefs = await _localPrefs();
    await prefs.setString(DatabaseCollections.cart, jsonEncode(snapshot));
  }

  @override
  Future<List<String>> loadFavoriteIds() async {
    final raw = (await _localPrefs()).getString(DatabaseCollections.favorites);
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw);
    if (decoded is! List) return [];
    return decoded.map((id) => id.toString()).toList();
  }

  @override
  Future<void> saveFavoriteIds(List<String> ids) async {
    final prefs = await _localPrefs();
    await prefs.setString(DatabaseCollections.favorites, jsonEncode(ids));
  }

  @override
  Future<Map<String, dynamic>?> loadProfileSession() async {
    final raw =
        (await _localPrefs()).getString(DatabaseCollections.profileSession);
    if (raw == null || raw.isEmpty) return null;
    final decoded = jsonDecode(raw);
    if (decoded is! Map) return null;
    return Map<String, dynamic>.from(decoded);
  }

  @override
  Future<void> saveProfileSession(Map<String, dynamic> session) async {
    final prefs = await _localPrefs();
    await prefs.setString(
      DatabaseCollections.profileSession,
      jsonEncode(session),
    );
  }

  Future<SharedPreferences> _localPrefs() => SharedPreferences.getInstance();

  Future<void> _writeCloudFeedback(List<FeedbackItem> messages) async {
    final prefs = await _localPrefs();
    await prefs.setString(
      DatabaseCollections.feedback,
      jsonEncode(messages.map((item) => item.toJson()).toList()),
    );
  }

  Future<DeviceSecretsStore> _deviceSecrets() async {
    final prefs = await SharedPreferences.getInstance();
    return DeviceSecretsStore(prefs);
  }

  @override
  Future<bool> isAdminDeviceClaimed() async {
    // First Claim остаётся на устройстве даже при облачном каталоге.
    return (await _deviceSecrets()).isAdminDeviceClaimed;
  }

  @override
  Future<void> claimAdminDevicePin(String pin) async {
    await (await _deviceSecrets()).claimAdminDevicePin(pin);
  }

  @override
  Future<bool> verifyAdminPin(String pin) async {
    return (await _deviceSecrets()).verifyAdminPin(pin);
  }

  @override
  Future<IntegrationKeys> loadIntegrationKeys() async {
    // TODO: в проде ключи POS/Toss — только на устройстве владельца,
    // не в общей таблице Supabase.
    return (await _deviceSecrets()).loadIntegrationKeys();
  }

  @override
  Future<void> saveIntegrationKeys(IntegrationKeys keys) async {
    await (await _deviceSecrets()).saveIntegrationKeys(keys);
  }

  @override
  Future<bool> checkSkladAvailability(String sku) async {
    if (sku.trim().isEmpty) return false;
    try {
      return await _invokeCheckSkladAvailabilityRpc(
        _supabaseClient,
        sku,
      );
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.checkSkladAvailability failed: $error');
      debugPrint('$stackTrace');
      return false;
    }
  }

  @override
  Future<bool> reserveProductForCheckout(String productId) async {
    if (productId.trim().isEmpty) return false;
    try {
      return await _invokeReserveProductForCheckoutRpc(
        _supabaseClient,
        productId,
      );
    } catch (error, stackTrace) {
      debugPrint(
        'CloudDatabaseService.reserveProductForCheckout failed: $error',
      );
      debugPrint('$stackTrace');
      return false;
    }
  }

  @override
  Future<void> releaseProductCheckout(String productId) async {
    if (productId.trim().isEmpty) return;
    try {
      await _invokeReleaseProductCheckoutRpc(_supabaseClient, productId);
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.releaseProductCheckout failed: $error');
      debugPrint('$stackTrace');
    }
  }

  @override
  Future<bool> confirmProductPaid(String productId) async {
    try {
      final result = await _supabaseClient.rpc(
        SkladAvailabilityRpc.confirmProductPaid,
        params: {SkladAvailabilityRpc.productIdParam: productId},
      );
      return result as bool? ?? false;
    } catch (e) {
      debugPrint('Ошибка confirmProductPaid: $e');
      return false;
    }
  }

  static String? _nonEmptyProfileName(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return trimmed;
  }

  UserProfile _userProfileFromAuth(User authUser, Map<String, dynamic>? row) {
    final bonus = (row?['bonus_balance'] as num?)?.toInt() ?? 0;
    final referred = row?['referred_by_seller'] as String?;
    final referredByUser = row?['referred_by_user_id']?.toString();
    final storedReferral = (row?['referral_code'] as String?)?.trim();
    final metadata = authUser.userMetadata;
    var resolvedName =
        _nonEmptyProfileName(metadata?['full_name'] as String?) ??
        _nonEmptyProfileName(metadata?['name'] as String?) ??
        _nonEmptyProfileName(metadata?['preferred_username'] as String?) ??
        _nonEmptyProfileName(row?['full_name'] as String?) ??
        '';
    if (resolvedName.isEmpty &&
        !isAnonymousAuthUser(authUser) &&
        authUser.email != null) {
      final email = authUser.email!.trim();
      if (email.isNotEmpty) {
        final at = email.indexOf('@');
        if (at > 0) {
          resolvedName = email.substring(0, at);
        }
      }
    }
    final shortId = authUser.id.replaceAll('-', '').substring(0, 8).toUpperCase();
    return UserProfile(
      id: authUser.id,
      name: resolvedName,
      email: authUser.email ?? '',
      bonusBalance: bonus,
      role: UserRole.customer,
      loyaltyCardNumber: (storedReferral != null && storedReferral.isNotEmpty)
          ? storedReferral
          : 'DJ-$shortId',
      referredBySeller: referred,
      referredByUserId: (referredByUser == null || referredByUser.isEmpty)
          ? null
          : referredByUser,
    );
  }

  Future<Map<String, dynamic>?> _fetchProfileRow(String userId) async {
    final row = await _supabaseClient
        .from('profiles')
        .select(
          'bonus_balance, referred_by_seller, referred_by_user_id, referral_code, full_name',
        )
        .eq('id', userId)
        .maybeSingle();
    if (row == null) {
      await _supabaseClient
          .from('profiles')
          .upsert({'id': userId}, onConflict: 'id');
      return _supabaseClient
          .from('profiles')
          .select(
            'bonus_balance, referred_by_seller, referred_by_user_id, referral_code, full_name',
          )
          .eq('id', userId)
          .maybeSingle();
    }
    return Map<String, dynamic>.from(row);
  }

  @override
  Future<String?> currentAuthUserId() async {
    return _supabaseClient.auth.currentUser?.id;
  }

  @override
  Future<UserProfile> signInCustomerWithSupabase() async {
    final auth = _supabaseClient.auth;
    if (auth.currentUser == null) {
      try {
        await auth.signInAnonymously();
      } on AuthException catch (error, stackTrace) {
        debugPrint(
          'CloudDatabaseService.signInAnonymously failed: '
          '${error.message} status=${error.statusCode}',
        );
        debugPrint('$stackTrace');
        rethrow;
      } catch (error, stackTrace) {
        debugPrint('CloudDatabaseService.signInAnonymously failed: $error');
        debugPrint('$stackTrace');
        rethrow;
      }
    }
    final authUser = auth.currentUser;
    if (authUser == null) {
      debugPrint(
        'CloudDatabaseService.signInCustomerWithSupabase: '
        'currentUser null after signInAnonymously',
      );
      throw StateError('Supabase auth session missing after sign-in');
    }
    debugPrint(
      'CloudDatabaseService.signInCustomerWithSupabase: session uid=${authUser.id}',
    );
    final row = await _fetchProfileRow(authUser.id);
    return _userProfileFromAuth(authUser, row);
  }

  @override
  Future<void> signOutSupabaseAuth() async {
    await _supabaseClient.auth.signOut();
  }

  @override
  Future<void> deleteCustomerAccount() async {
    if (_supabaseClient.auth.currentUser == null) {
      throw StateError('deleteCustomerAccount: нет активной сессии');
    }
    try {
      await _supabaseClient.rpc('delete_my_account');
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.deleteCustomerAccount failed: $error');
      debugPrint('$stackTrace');
      rethrow;
    } finally {
      await signOutSupabaseAuth();
    }
    await saveCartSnapshot({});
    await saveFavoriteIds([]);
  }

  static bool isAnonymousAuthUser(User? authUser) {
    if (authUser == null) return false;
    if (authUser.isAnonymous) return true;
    final provider = authUser.appMetadata['provider'];
    return provider == 'anonymous';
  }

  @override
  Future<bool> isCurrentAuthAnonymous() async {
    return isAnonymousAuthUser(_supabaseClient.auth.currentUser);
  }

  static String _oauthRedirectTo() => supabaseOAuthRedirectTo();

  static LaunchMode _oauthLaunchMode() {
    return kIsWeb ? LaunchMode.platformDefault : LaunchMode.externalApplication;
  }

  static bool _isIdentityAlreadyLinkedAuthError(AuthException error) {
    final lower = '${error.message} ${error.statusCode ?? ''}'.toLowerCase();
    return lower.contains('identity_already_exists') ||
        lower.contains('already exists') ||
        lower.contains('already registered') ||
        lower.contains('manual linking');
  }

  static void _logLinkOAuthError(Object error, StackTrace stackTrace) {
    if (error is AuthException) {
      debugPrint(
        'linkOAuthProvider failed: ${error.message} '
        'status=${error.statusCode}',
      );
    } else if (error is StateError) {
      debugPrint('linkOAuthProvider failed: $error');
    } else if (error is TimeoutException) {
      debugPrint('linkOAuthProvider failed: $error');
    } else {
      debugPrint('linkOAuthProvider failed: $error');
    }
    debugPrint('$stackTrace');
  }

  Future<void> _launchOAuthAndWaitForSession({
    required Completer<void> sessionCompleter,
    required Future<bool> Function() launch,
  }) async {
    AppLifecycleListener? lifecycleListener;
    Timer? resumeGraceTimer;

    void disposeLifecycle() {
      resumeGraceTimer?.cancel();
      resumeGraceTimer = null;
      lifecycleListener?.dispose();
      lifecycleListener = null;
    }

    try {
      final launched = await launch();
      if (!launched) {
        throw StateError('linkOAuthProvider: не удалось открыть OAuth');
      }

      if (kIsWeb) {
        await Future<void>.delayed(const Duration(seconds: 2));
        if (!isAnonymousAuthUser(_supabaseClient.auth.currentUser)) {
          if (!sessionCompleter.isCompleted) {
            sessionCompleter.complete();
          }
          return;
        }
        debugPrint(
          'linkOAuthProvider: Web OAuth launched — redirect/session pending',
        );
        return;
      }

      lifecycleListener = AppLifecycleListener(
        onStateChange: (AppLifecycleState state) {
          if (state != AppLifecycleState.resumed) return;
          if (sessionCompleter.isCompleted) return;
          resumeGraceTimer?.cancel();
          resumeGraceTimer = Timer(const Duration(milliseconds: 2500), () {
            if (sessionCompleter.isCompleted) return;
            if (isAnonymousAuthUser(_supabaseClient.auth.currentUser)) {
              sessionCompleter.completeError(
                AuthException('OAuth cancelled or not completed'),
              );
            }
          });
        },
      );

      await sessionCompleter.future.timeout(
        const Duration(minutes: 5),
        onTimeout: () {
          throw TimeoutException(
            'linkOAuthProvider: истекло время ожидания OAuth',
          );
        },
      );
    } on AuthException catch (error, stackTrace) {
      _logLinkOAuthError(error, stackTrace);
      rethrow;
    } on StateError catch (error, stackTrace) {
      _logLinkOAuthError(error, stackTrace);
      rethrow;
    } on TimeoutException catch (error, stackTrace) {
      _logLinkOAuthError(error, stackTrace);
      rethrow;
    } catch (error, stackTrace) {
      _logLinkOAuthError(error, stackTrace);
      rethrow;
    } finally {
      disposeLifecycle();
    }
  }

  Future<void> _signInWithOAuthFallback({
    required OAuthProvider oauthProvider,
    required String redirectTo,
    required LaunchMode launchMode,
    required Completer<void> sessionCompleter,
  }) async {
    debugPrint(
      'linkOAuthProvider: identity already exists — signInWithOAuth fallback',
    );
    await _launchOAuthAndWaitForSession(
      sessionCompleter: sessionCompleter,
      launch: () => _supabaseClient.auth.signInWithOAuth(
        oauthProvider,
        redirectTo: redirectTo,
        authScreenLaunchMode: launchMode,
      ),
    );
  }

  @override
  Future<UserProfile> linkOAuthProvider(OAuthLinkProvider provider) async {
    final current = _supabaseClient.auth.currentUser;
    if (current == null) {
      throw StateError('linkOAuthProvider: нет активной сессии');
    }
    if (!isAnonymousAuthUser(current)) {
      throw StateError('linkOAuthProvider: аккаунт уже привязан');
    }

    final oauthProvider = switch (provider) {
      OAuthLinkProvider.google => OAuthProvider.google,
      OAuthLinkProvider.apple => OAuthProvider.apple,
    };

    final redirectTo = _oauthRedirectTo();
    final launchMode = _oauthLaunchMode();

    final completer = Completer<void>();
    late final StreamSubscription<AuthState> subscription;
    subscription = _supabaseClient.auth.onAuthStateChange.listen((data) {
      final linked = data.session?.user;
      if (linked == null) return;
      if (!isAnonymousAuthUser(linked)) {
        if (!completer.isCompleted) completer.complete();
      }
    });

    OAuthCallbackBus.beginSession(
      OAuthLinkWaitHandle(
        sessionCompleter: completer,
        runSignInOAuthFallback: () => _signInWithOAuthFallback(
          oauthProvider: oauthProvider,
          redirectTo: redirectTo,
          launchMode: launchMode,
          sessionCompleter: completer,
        ),
      ),
    );

    try {
      if (kIsWeb) {
        try {
          await _launchOAuthAndWaitForSession(
            sessionCompleter: completer,
            launch: () => _supabaseClient.auth.linkIdentity(
              oauthProvider,
              redirectTo: redirectTo,
              authScreenLaunchMode: launchMode,
            ),
          );
        } on AuthException catch (error, stackTrace) {
          if (_isIdentityAlreadyLinkedAuthError(error)) {
            await _signInWithOAuthFallback(
              oauthProvider: oauthProvider,
              redirectTo: redirectTo,
              launchMode: launchMode,
              sessionCompleter: completer,
            );
          } else {
            _logLinkOAuthError(error, stackTrace);
            rethrow;
          }
        }
      } else {
        await _launchOAuthAndWaitForSession(
          sessionCompleter: completer,
          launch: () => _supabaseClient.auth.signInWithOAuth(
            oauthProvider,
            redirectTo: redirectTo,
            authScreenLaunchMode: launchMode,
          ),
        );
      }
    } finally {
      OAuthCallbackBus.endSession();
      await subscription.cancel();
    }

    final refreshed = await refreshCustomerProfileFromCloud();
    if (refreshed == null) {
      throw StateError('linkOAuthProvider: профиль недоступен после link');
    }
    debugPrint(
      'linkOAuthProvider: linked uid=${refreshed.id} provider=$provider',
    );
    return refreshed;
  }

  @override
  Future<UserProfile?> refreshCustomerProfileFromCloud() async {
    final authUser = _supabaseClient.auth.currentUser;
    if (authUser == null) return null;
    final row = await _fetchProfileRow(authUser.id);
    return _userProfileFromAuth(authUser, row);
  }

  @override
  Future<int> fetchBonusBalanceForCurrentUser() async {
    final userId = await currentAuthUserId();
    if (userId == null) return 0;
    final row = await _fetchProfileRow(userId);
    return (row?['bonus_balance'] as num?)?.toInt() ?? 0;
  }

  @override
  Future<SellerReferralApplyResult> applySellerReferralPromo(
    String promoCode,
  ) async {
    try {
      final result = await _supabaseClient.rpc(
        ProfileBonusRpc.applySellerReferralPromo,
        params: {ProfileBonusRpc.promoCodeParam: promoCode},
      );
      if (result is Map) {
        return SellerReferralApplyResult.fromJson(
          Map<String, dynamic>.from(result),
        );
      }
      return const SellerReferralApplyResult(ok: false, errorCode: 'bad_response');
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.applySellerReferralPromo failed: $error');
      debugPrint('$stackTrace');
      return const SellerReferralApplyResult(ok: false, errorCode: 'network');
    }
  }

  @override
  Future<UserReferralApplyResult> applyUserReferralCode(String code) async {
    try {
      final result = await _supabaseClient.rpc(
        ProfileBonusRpc.applyUserReferralCode,
        params: {ProfileBonusRpc.userReferralCodeParam: code},
      );
      if (result is Map) {
        return UserReferralApplyResult.fromJson(
          Map<String, dynamic>.from(result),
        );
      }
      return const UserReferralApplyResult(ok: false, errorCode: 'bad_response');
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.applyUserReferralCode failed: $error');
      debugPrint('$stackTrace');
      return const UserReferralApplyResult(ok: false, errorCode: 'network');
    }
  }

  @override
  Future<SellerItem?> findActiveSellerByPromoCode(String promoCode) async {
    final code = SellerItem.normalizePromoCode(promoCode);
    if (code.isEmpty) return null;
    try {
      final row = await _supabaseClient
          .from('sellers')
          .select(
            'promo_code, name, is_active, buyer_bonus_krw, buyer_bonus_percent, '
            'gold_commission_percent, silver_commission_percent, '
            'app_gold_commission_percent, app_silver_commission_percent, '
            'app_gold_buyer_discount_percent, app_silver_buyer_discount_percent, '
            'created_at',
          )
          .eq('promo_code', code)
          .eq('is_active', true)
          .maybeSingle();
      if (row == null) return null;
      return _sellerRowToItem(Map<String, dynamic>.from(row));
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.findActiveSellerByPromoCode failed: $error');
      debugPrint('$stackTrace');
      rethrow;
    }
  }

  @override
  Future<AppMarketingSettings> getAppMarketingSettings() async {
    try {
      final row = await _supabaseClient
          .from('app_settings')
          .select('welcome_bonus_enabled, welcome_bonus_amount')
          .eq('id', 1)
          .maybeSingle();
      if (row == null) return AppMarketingSettings.defaults;
      final map = Map<String, dynamic>.from(row);
      return AppMarketingSettings(
        welcomeBonusEnabled: map['welcome_bonus_enabled'] as bool? ?? false,
        welcomeBonusAmountKrw:
            (map['welcome_bonus_amount'] as num?)?.toInt() ?? 0,
      );
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.getAppMarketingSettings failed: $error');
      debugPrint('$stackTrace');
      return AppMarketingSettings.defaults;
    }
  }

  @override
  Future<bool> fetchNewYearThemeEnabled() async {
    try {
      final row = await _supabaseClient
          .from('app_settings')
          .select('new_year_theme_enabled')
          .eq('id', 1)
          .maybeSingle();
      if (row == null) return false;
      return row['new_year_theme_enabled'] as bool? ?? false;
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.fetchNewYearThemeEnabled failed: $error');
      debugPrint('$stackTrace');
      return false;
    }
  }

  @override
  Future<bool> setNewYearThemeEnabled(bool enabled) async {
    try {
      final result = await _supabaseClient.rpc(
        'set_new_year_theme_enabled',
        params: {'p_enabled': enabled},
      );
      if (result is bool) return result;
      return enabled;
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.setNewYearThemeEnabled failed: $error');
      debugPrint('$stackTrace');
      rethrow;
    }
  }

  @override
  Future<BonusAndPromoStats> getBonusAndPromoStats() async {
    try {
      final result = await _supabaseClient.rpc(BonusPromoRpc.getBonusAndPromoStats);
      if (result is Map) {
        return BonusAndPromoStats.fromJson(Map<String, dynamic>.from(result));
      }
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.getBonusAndPromoStats failed: $error');
      debugPrint('$stackTrace');
    }
    return BonusAndPromoStats.defaults;
  }

  @override
  Future<GooglePlayInstallsStats> fetchGooglePlayInstallsStats() async {
    try {
      final result = await _supabaseClient.rpc(
        AppSettingsRpc.getGooglePlayInstallsStats,
      );
      if (result is Map) {
        return GooglePlayInstallsStats.fromJson(
          Map<String, dynamic>.from(result),
        );
      }
    } catch (error, stackTrace) {
      debugPrint(
        'CloudDatabaseService.fetchGooglePlayInstallsStats rpc failed: $error',
      );
      debugPrint('$stackTrace');
    }

    try {
      final row = await _supabaseClient
          .from('app_settings')
          .select('google_play_installs_count, google_play_installs_synced_at')
          .eq('id', 1)
          .maybeSingle();
      if (row != null) {
        final map = Map<String, dynamic>.from(row);
        return GooglePlayInstallsStats.fromJson({
          'count': map['google_play_installs_count'],
          'synced_at': map['google_play_installs_synced_at'],
        });
      }
    } catch (error, stackTrace) {
      debugPrint(
        'CloudDatabaseService.fetchGooglePlayInstallsStats select failed: $error',
      );
      debugPrint('$stackTrace');
    }
    return GooglePlayInstallsStats.empty;
  }

  static String _kstIsoDate(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  @override
  Future<OnlineSalesReportSummary> getOnlineSalesReportSummary({
    required DateTime dateFrom,
    required DateTime dateTo,
  }) async {
    try {
      final result = await _supabaseClient.rpc(
        OnlineSalesReportRpc.getOnlineSalesReportSummary,
        params: {
          OnlineSalesReportRpc.dateFrom: _kstIsoDate(dateFrom),
          OnlineSalesReportRpc.dateTo: _kstIsoDate(dateTo),
        },
      );
      if (result is Map) {
        return OnlineSalesReportSummary.fromJson(
          Map<String, dynamic>.from(result),
        );
      }
    } catch (error, stackTrace) {
      debugPrint(
        'CloudDatabaseService.getOnlineSalesReportSummary failed: $error',
      );
      debugPrint('$stackTrace');
    }
    return OnlineSalesReportSummary.empty;
  }

  @override
  Future<List<OnlineSalesReportLine>> listOnlineSalesReport({
    required DateTime dateFrom,
    required DateTime dateTo,
    String? sellerQuery,
    int limit = 200,
    int offset = 0,
  }) async {
    try {
      final q = sellerQuery?.trim();
      final response = await _supabaseClient.rpc(
        OnlineSalesReportRpc.listOnlineSalesReport,
        params: {
          OnlineSalesReportRpc.dateFrom: _kstIsoDate(dateFrom),
          OnlineSalesReportRpc.dateTo: _kstIsoDate(dateTo),
          OnlineSalesReportRpc.sellerQuery:
              (q == null || q.isEmpty) ? null : q,
          OnlineSalesReportRpc.limit: limit,
          OnlineSalesReportRpc.offset: offset,
        },
      );
      if (response is! List) return const [];
      return response
          .map(
            (row) => OnlineSalesReportLine.fromRpc(
              Map<String, dynamic>.from(row as Map),
            ),
          )
          .toList();
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.listOnlineSalesReport failed: $error');
      debugPrint('$stackTrace');
      rethrow;
    }
  }

  @override
  Future<bool> updateBonusAndPromoSettings({
    required double bonusCheckoutMaxPercent,
    required bool promoFirstSubscribersEnabled,
    required int promoFirstSubscribersLimit,
    required int promoFirstSubscribersAmount,
  }) async {
    try {
      final result = await _supabaseClient.rpc(
        BonusPromoRpc.updateBonusAndPromoSettings,
        params: {
          'p_bonus_checkout_max_percent': bonusCheckoutMaxPercent,
          'p_promo_enabled': promoFirstSubscribersEnabled,
          'p_promo_limit': promoFirstSubscribersLimit,
          'p_promo_amount': promoFirstSubscribersAmount,
        },
      );
      return result == true;
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.updateBonusAndPromoSettings failed: $error');
      debugPrint('$stackTrace');
      rethrow;
    }
  }

  @override
  Future<List<PromoBannerItem>> fetchActivePromoBanners() async {
    try {
      final rows = await _supabaseClient
          .from('promo_banners')
          .select()
          .eq('is_active', true)
          .order('sort_order', ascending: true)
          .order('created_at', ascending: true);
      final list = rows
          .map((row) => PromoBannerItem.fromRow(Map<String, dynamic>.from(row)))
          .toList();
      if (list.isNotEmpty) return list;
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.fetchActivePromoBanners failed: $error');
      debugPrint('$stackTrace');
    }
    return PromoBannerItem.storefrontFallback;
  }

  @override
  Future<List<PromoBannerItem>> listAllPromoBannersForAdmin() async {
    try {
      final response = await _supabaseClient.rpc(
        BonusPromoRpc.listAllPromoBannersForAdmin,
      );
      if (response is! List) return const [];
      return response
          .map((row) => PromoBannerItem.fromRow(Map<String, dynamic>.from(row as Map)))
          .toList();
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.listAllPromoBannersForAdmin failed: $error');
      debugPrint('$stackTrace');
      return const [];
    }
  }

  static Map<String, dynamic> _promoBannerUpsertParams(PromoBannerItem banner) {
    return {
      'p_id': banner.id,
      'p_sort_order': banner.sortOrder,
      'p_is_active': banner.isActive,
      'p_banner_kind': banner.bannerKind,
      'p_badge_ru': banner.badgeRu,
      'p_badge_ko': banner.badgeKo,
      'p_badge_en': banner.badgeEn,
      'p_badge_kk': banner.badgeKk,
      'p_badge_uz': banner.badgeUz,
      'p_title_ru': banner.titleRu,
      'p_title_ko': banner.titleKo,
      'p_title_en': banner.titleEn,
      'p_title_kk': banner.titleKk,
      'p_title_uz': banner.titleUz,
      'p_subtitle_ru': banner.subtitleRu,
      'p_subtitle_ko': banner.subtitleKo,
      'p_subtitle_en': banner.subtitleEn,
      'p_subtitle_kk': banner.subtitleKk,
      'p_subtitle_uz': banner.subtitleUz,
      'p_fine_print_ru': banner.finePrintRu,
      'p_fine_print_ko': banner.finePrintKo,
      'p_fine_print_en': banner.finePrintEn,
      'p_fine_print_kk': banner.finePrintKk,
      'p_fine_print_uz': banner.finePrintUz,
    };
  }

  @override
  Future<String> upsertPromoBanner(PromoBannerItem banner) async {
    final result = await _supabaseClient.rpc(
      BonusPromoRpc.upsertPromoBanner,
      params: _promoBannerUpsertParams(banner),
    );
    if (result == null) throw StateError('upsert_promo_banner returned null');
    return result.toString();
  }

  @override
  Future<bool> deletePromoBanner(String id) async {
    try {
      final result = await _supabaseClient.rpc(
        BonusPromoRpc.deletePromoBanner,
        params: {'p_id': id},
      );
      return result == true;
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.deletePromoBanner failed: $error');
      debugPrint('$stackTrace');
      return false;
    }
  }

  @override
  Future<int> countPendingScrapIntakeTransfers() async {
    try {
      final rows = await _supabaseClient
          .from('scrap_metal_intakes')
          .select('id')
          .eq('status', 'in_transfer')
          .eq('transfer_to_store', 'ICN');
      return rows.length;
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.countPendingScrapIntakeTransfers failed: $error');
      debugPrint('$stackTrace');
      return 0;
    }
  }

  static const _postgrestPageSize = 1000;

  /// Поля для бирки (краткое описание — колонка `notes`, см. JewelryLabelData).
  static const _labelProductRowColumns =
      'id, sku, stock_quantity, weight_grams, size_value, size_text, available_sizes, '
      'metal_type, gem_inserts, notes, name, category, price, sale_price, '
      'manufacturer, metal, insert, warehouse_attributes, qr_code_payload';

  static const _adminCatalogProductColumns =
      '$_labelProductRowColumns, additional_images, image_url, status, '
      'store_location, gallery_slots';

  @override
  Future<List<Map<String, dynamic>>> fetchAllProductRowsForAdminCatalog() async {
    final all = <Map<String, dynamic>>[];
    var from = 0;
    try {
      for (;;) {
        final to = from + _postgrestPageSize - 1;
        final rows = await _supabaseClient
            .from('products')
            .select(_adminCatalogProductColumns)
            .order('updated_at', ascending: false)
            .range(from, to);
        if (rows.isEmpty) break;
        for (final row in rows) {
          all.add(Map<String, dynamic>.from(row));
        }
        if (rows.length < _postgrestPageSize) break;
        from += _postgrestPageSize;
      }
      return all;
    } catch (error, stackTrace) {
      debugPrint(
        'CloudDatabaseService.fetchAllProductRowsForAdminCatalog failed: $error',
      );
      debugPrint('$stackTrace');
      return all;
    }
  }

  @override
  Future<List<Map<String, dynamic>>> fetchFacetedProducts({
    List<String>? metalTags,
    List<String>? categoryTags,
    List<String>? advancedTags,
    double? minPrice,
    double? maxPrice,
    double goldGramPrice = 95000.0,
    double silverGramPrice = 3500.0,
    double? exactWeight,
    String? sizeQuery,
    String? skuQuery,
    String? storeLocation,
  }) async {
    try {
      final skuTrimmed = skuQuery?.trim();
      final sizeTrimmed = sizeQuery?.trim().replaceAll(',', '.');
      final store = storeLocation?.trim().toUpperCase();
      final response = await _supabaseClient.rpc(
        CatalogFacetedRpc.getAdvancedFacetedProducts,
        params: {
          CatalogFacetedRpc.metalTagsParam: _rpcTagArray(metalTags),
          CatalogFacetedRpc.categoryTagsParam: _rpcTagArray(categoryTags),
          CatalogFacetedRpc.advancedTagsParam: _rpcTagArray(advancedTags),
          CatalogFacetedRpc.minPriceParam: minPrice,
          CatalogFacetedRpc.maxPriceParam: maxPrice,
          CatalogFacetedRpc.goldGramPriceParam: goldGramPrice,
          CatalogFacetedRpc.silverGramPriceParam: silverGramPrice,
          CatalogFacetedRpc.exactWeightParam: exactWeight,
          CatalogFacetedRpc.sizeQueryParam:
              (sizeTrimmed == null || sizeTrimmed.isEmpty) ? null : sizeTrimmed,
          CatalogFacetedRpc.skuQueryParam:
              (skuTrimmed == null || skuTrimmed.isEmpty) ? null : skuTrimmed,
          CatalogFacetedRpc.storeLocationParam:
              (store == StoreLocationCode.icn ||
                      store == StoreLocationCode.ans)
                  ? store
                  : null,
        },
      );
      return _mapRpcRows(response);
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.fetchFacetedProducts failed: $error');
      debugPrint('$stackTrace');
      return const [];
    }
  }

  @override
  Future<List<Map<String, dynamic>>> searchDraftProducts(String query) async {
    try {
      final response = await _supabaseClient.rpc(
        CatalogFacetedRpc.searchDraftProducts,
        params: {CatalogFacetedRpc.searchQueryParam: query},
      );
      return _mapRpcRows(response);
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.searchDraftProducts failed: $error');
      debugPrint('$stackTrace');
      return const [];
    }
  }

  @override
  Future<int> countPendingDraftIntake() async {
    try {
      final response = await _supabaseClient.rpc(
        CatalogFacetedRpc.countPendingDraftIntake,
      );
      final map = _rpcJsonMap(response);
      if (map['ok'] != true) return 0;
      final raw = map['count'];
      if (raw is num) return raw.round();
      return int.tryParse('$raw') ?? 0;
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.countPendingDraftIntake failed: $error');
      debugPrint('$stackTrace');
      return 0;
    }
  }

  @override
  Future<List<String>> fetchJewelryThesaurusSlang() async {
    try {
      final rows = await _supabaseClient
          .from('jewelry_thesaurus')
          .select('slang_word')
          .order('slang_word');
      final words = <String>[];
      for (final row in rows) {
        final map = Map<String, dynamic>.from(row as Map);
        final word = map['slang_word']?.toString().trim() ?? '';
        if (word.isNotEmpty) words.add(word);
      }
      return words;
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.fetchJewelryThesaurusSlang failed: $error');
      debugPrint('$stackTrace');
      return const [];
    }
  }

  @override
  Future<bool> activateDraftProductBySku(String sku) async {
    final normalized = sku.trim();
    if (normalized.isEmpty) return false;
    try {
      final result = await _supabaseClient.rpc(
        AdminCatalogRpc.activateDraftBySku,
        params: {
          AdminCatalogRpc.skuParam: normalized,
          AdminOrdersRpc.adminEmailParam: AdminOrdersRpc.adminEmail,
        },
      );
      return result == true;
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.activateDraftProductBySku failed: $error');
      debugPrint('$stackTrace');
      return false;
    }
  }

  static DraftActivateResult _parseDraftActivateRpc(dynamic result) {
    if (result is Map) {
      final map = Map<String, dynamic>.from(result);
      if (map['ok'] == true) {
        return (
          ok: true,
          id: map['id']?.toString(),
          sku: map['sku']?.toString(),
          storeLocation: map['store_location']?.toString(),
          error: null,
          transferResolution: map['transfer_resolution']?.toString(),
          transferFrom: map['transfer_from']?.toString(),
          transferTo: map['transfer_to']?.toString(),
        );
      }
      final message = map['error']?.toString().trim();
      return (
        ok: false,
        id: null,
        sku: null,
        storeLocation: null,
        error: message == null || message.isEmpty ? 'Ошибка сервера' : message,
        transferResolution: null,
        transferFrom: null,
        transferTo: null,
      );
    }
    return (
      ok: false,
      id: null,
      sku: null,
      storeLocation: null,
      error: 'Неизвестный ответ сервера',
      transferResolution: null,
      transferFrom: null,
      transferTo: null,
    );
  }

  @override
  Future<DraftActivateResult> activateDraftProductById({
    required String id,
    String? notes,
    String? storeLocation,
  }) async {
    final productId = id.trim();
    if (productId.isEmpty) {
      return (
        ok: false,
        id: null,
        sku: null,
        storeLocation: null,
        error: 'Пустой id',
        transferResolution: null,
        transferFrom: null,
        transferTo: null,
      );
    }
    try {
      final params = <String, dynamic>{
        AdminCatalogRpc.draftProductIdParam: productId,
        AdminOrdersRpc.adminEmailParam: AdminOrdersRpc.adminEmail,
      };
      final trimmedNotes = notes?.trim();
      if (trimmedNotes != null && trimmedNotes.isNotEmpty) {
        params[AdminCatalogRpc.draftNotesParam] = trimmedNotes;
      }
      final trimmedStore = storeLocation?.trim();
      if (trimmedStore != null && trimmedStore.isNotEmpty) {
        params[AdminCatalogRpc.draftStoreLocationParam] = trimmedStore;
      }
      final result = await _supabaseClient.rpc(
        AdminCatalogRpc.activateDraftById,
        params: params,
      );
      return _parseDraftActivateRpc(result);
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.activateDraftProductById failed: $error');
      debugPrint('$stackTrace');
      return (
        ok: false,
        id: null,
        sku: null,
        storeLocation: null,
        error: error.toString(),
        transferResolution: null,
        transferFrom: null,
        transferTo: null,
      );
    }
  }

  @override
  Future<int> activateDraftProductsByIds(List<String> ids) async {
    final normalized = ids
        .map((id) => id.trim())
        .where((id) => id.isNotEmpty)
        .toList(growable: false);
    if (normalized.isEmpty) return 0;
    try {
      final result = await _supabaseClient.rpc(
        AdminCatalogRpc.activateDraftsByIds,
        params: {
          AdminCatalogRpc.draftIdsParam: normalized,
          AdminOrdersRpc.adminEmailParam: AdminOrdersRpc.adminEmail,
        },
      );
      if (result is Map) {
        final map = Map<String, dynamic>.from(result);
        if (map['ok'] == true) {
          final activated = map['activated'];
          if (activated is num) return activated.toInt();
          return int.tryParse(activated?.toString() ?? '') ?? 0;
        }
      }
      return 0;
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.activateDraftProductsByIds failed: $error');
      debugPrint('$stackTrace');
      return 0;
    }
  }

  @override
  Future<int> activateAllDraftProducts() async {
    try {
      final result = await _supabaseClient.rpc(
        AdminCatalogRpc.activateAllDrafts,
        params: {AdminOrdersRpc.adminEmailParam: AdminOrdersRpc.adminEmail},
      );
      if (result is num) return result.toInt();
      return int.tryParse(result?.toString() ?? '') ?? 0;
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.activateAllDraftProducts failed: $error');
      debugPrint('$stackTrace');
      return 0;
    }
  }

  static DraftStoreLocationResult _parseDraftStoreLocationRpc(dynamic result) {
    if (result is Map) {
      final map = Map<String, dynamic>.from(result);
      final ok = map['ok'] == true;
      if (ok) {
        final loc = map['store_location'];
        final locText = loc == null ? null : loc.toString().trim();
        return (
          ok: true,
          storeLocation: locText == null || locText.isEmpty ? null : locText,
          error: null,
        );
      }
      final message = map['error']?.toString().trim();
      return (
        ok: false,
        storeLocation: null,
        error: message == null || message.isEmpty
            ? 'Неизвестная ошибка сервера'
            : message,
      );
    }
    return (ok: false, storeLocation: null, error: 'Неизвестный ответ сервера');
  }

  static DraftUpdateResult _parseDraftUpdateRpc(dynamic result) {
    if (result is Map) {
      final map = Map<String, dynamic>.from(result);
      if (map['ok'] == true) {
        return (
          ok: true,
          id: map['id']?.toString(),
          sku: map['sku']?.toString(),
          error: null,
        );
      }
      final message = map['error']?.toString().trim();
      return (
        ok: false,
        id: null,
        sku: null,
        error: message == null || message.isEmpty ? 'Ошибка сервера' : message,
      );
    }
    return (ok: false, id: null, sku: null, error: 'Неизвестный ответ сервера');
  }

  @override
  Future<DraftUpdateResult> updateDraftProduct(
    Map<String, dynamic> payload,
  ) async {
    try {
      final body = Map<String, dynamic>.from(payload);
      final result = await _supabaseClient.rpc(
        AdminCatalogRpc.updateDraftProduct,
        params: {
          AdminCatalogRpc.draftPayloadParam: body,
          AdminOrdersRpc.adminEmailParam: AdminOrdersRpc.adminEmail,
        },
      );
      return _parseDraftUpdateRpc(result);
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.updateDraftProduct failed: $error');
      debugPrint('$stackTrace');
      return (ok: false, id: null, sku: null, error: error.toString());
    }
  }

  @override
  Future<DraftStoreLocationResult> setDraftProductStoreLocation({
    required String id,
    String? storeLocation,
  }) async {
    final productId = id.trim();
    if (productId.isEmpty) {
      return (ok: false, storeLocation: null, error: 'Укажите id черновика');
    }
    try {
      final params = <String, dynamic>{
        AdminCatalogRpc.draftProductIdParam: productId,
        AdminOrdersRpc.adminEmailParam: AdminOrdersRpc.adminEmail,
      };
      if (storeLocation == null || storeLocation == StoreLocationCode.unselected) {
        params[AdminCatalogRpc.draftStoreLocationParam] = null;
      } else {
        params[AdminCatalogRpc.draftStoreLocationParam] =
            normalizeStoreLocationCode(storeLocation: storeLocation);
      }
      final result = await _supabaseClient.rpc(
        AdminCatalogRpc.setDraftStoreLocation,
        params: params,
      );
      return _parseDraftStoreLocationRpc(result);
    } catch (error, stackTrace) {
      debugPrint(
        'CloudDatabaseService.setDraftProductStoreLocation failed: $error',
      );
      debugPrint('$stackTrace');
      return (ok: false, storeLocation: null, error: error.toString());
    }
  }

  static ScrapMetalUpsertResult _parseScrapUpsertRpc(dynamic result) {
    if (result is Map) {
      final map = Map<String, dynamic>.from(result);
      if (map['ok'] == true) {
        return (ok: true, id: map['id']?.toString(), error: null);
      }
      final message = map['error']?.toString().trim();
      return (
        ok: false,
        id: null,
        error: message == null || message.isEmpty ? 'Ошибка сервера' : message,
      );
    }
    return (ok: false, id: null, error: 'Неизвестный ответ сервера');
  }

  static String? _formatScrapFilterDate(DateTime? value) {
    if (value == null) return null;
    final local = DateTime(value.year, value.month, value.day);
    return '${local.year.toString().padLeft(4, '0')}-'
        '${local.month.toString().padLeft(2, '0')}-'
        '${local.day.toString().padLeft(2, '0')}';
  }

  @override
  Future<ScrapMetalUpsertResult> upsertScrapMetalIntake(
    Map<String, dynamic> payload,
  ) async {
    try {
      final result = await _supabaseClient.rpc(
        ScrapMetalRpc.upsert,
        params: {ScrapMetalRpc.payloadParam: payload},
      );
      return _parseScrapUpsertRpc(result);
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.upsertScrapMetalIntake failed: $error');
      debugPrint('$stackTrace');
      return (ok: false, id: null, error: error.toString());
    }
  }

  @override
  Future<List<Map<String, dynamic>>> listScrapMetalIntakes({
    String? storeLocation,
    String? metal,
    String? status,
    DateTime? dateFrom,
    DateTime? dateTo,
  }) async {
    try {
      final params = <String, dynamic>{
        ScrapMetalRpc.metalParam: metal?.trim(),
        ScrapMetalRpc.statusParam: status?.trim(),
        ScrapMetalRpc.dateFromParam: _formatScrapFilterDate(dateFrom),
        ScrapMetalRpc.dateToParam: _formatScrapFilterDate(dateTo),
      };
      final loc = storeLocation?.trim().toUpperCase();
      if (loc != null && loc.isNotEmpty && loc != 'ALL') {
        params[ScrapMetalRpc.storeLocationParam] = loc;
      }
      final result = await _supabaseClient.rpc(ScrapMetalRpc.list, params: params);
      if (result is! List) return const [];
      return result
          .map((row) => Map<String, dynamic>.from(row as Map))
          .toList();
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.listScrapMetalIntakes failed: $error');
      debugPrint('$stackTrace');
      return const [];
    }
  }

  @override
  Future<ScrapMetalWriteOffResult> writeOffScrapMetalIntakes({
    required List<String> ids,
    String? note,
  }) async {
    final uuids = ids.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    if (uuids.isEmpty) {
      return (ok: false, writtenOff: 0, error: 'Выберите акты');
    }
    try {
      final result = await _supabaseClient.rpc(
        ScrapMetalRpc.writeOff,
        params: {
          ScrapMetalRpc.idsParam: uuids,
          ScrapMetalRpc.noteParam: note?.trim(),
        },
      );
      if (result is Map) {
        final map = Map<String, dynamic>.from(result);
        if (map['ok'] == true) {
          final count = (map['written_off'] as num?)?.toInt() ?? uuids.length;
          return (ok: true, writtenOff: count, error: null);
        }
        return (
          ok: false,
          writtenOff: 0,
          error: map['error']?.toString() ?? 'Ошибка списания',
        );
      }
      return (ok: false, writtenOff: 0, error: 'Неизвестный ответ');
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.writeOffScrapMetalIntakes failed: $error');
      debugPrint('$stackTrace');
      return (ok: false, writtenOff: 0, error: error.toString());
    }
  }

  @override
  Future<ScrapMetalDeleteResult> deleteScrapMetalIntake(String id) async {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      return (ok: false, error: 'Укажите id');
    }
    try {
      final result = await _supabaseClient.rpc(
        ScrapMetalRpc.delete,
        params: {ScrapMetalRpc.idParam: trimmed},
      );
      if (result is Map && result['ok'] == true) {
        return (ok: true, error: null);
      }
      final err = result is Map ? result['error']?.toString() : null;
      return (ok: false, error: err ?? 'Удаление не выполнено');
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.deleteScrapMetalIntake failed: $error');
      debugPrint('$stackTrace');
      return (ok: false, error: error.toString());
    }
  }

  @override
  Future<Map<String, dynamic>> getScrapBalances({String? branch}) {
    final store = branch?.trim().toUpperCase();
    final params = <String, dynamic>{};
    if (store != null && store.isNotEmpty && store != 'ALL') {
      params[ScrapLedgerRpc.branch] = store;
    } else {
      // Явный ALL: PostgREST без параметра иногда оставляет устаревший p_branch.
      params[ScrapLedgerRpc.branch] = 'ALL';
    }
    return _reservationRpc(ScrapLedgerRpc.balances, params);
  }

  @override
  Future<Map<String, dynamic>> writeOffScrap({
    required String branch,
    required String purity,
    required double weightG,
    String movementType = 'write_off',
    required String recipientOrReason,
    String? comment,
    String? sellerCode,
  }) {
    final note = comment?.trim();
    final code = sellerCode?.trim();
    return _reservationRpc(ScrapLedgerRpc.writeOff, {
      ScrapLedgerRpc.branch: branch.trim(),
      ScrapLedgerRpc.purity: purity.trim(),
      ScrapLedgerRpc.weightG: weightG,
      ScrapLedgerRpc.movementType: movementType.trim(),
      ScrapLedgerRpc.recipientOrReason: recipientOrReason.trim(),
      if (note != null && note.isNotEmpty) ScrapLedgerRpc.comment: note,
      if (code != null && code.isNotEmpty) ScrapLedgerRpc.sellerCode: code,
    });
  }

  @override
  Future<Map<String, dynamic>> listScrapLedger({
    String? branch,
    String? purity,
    String filter = 'all',
    String? dateFromKst,
    String? dateToKst,
    int limit = 50,
    int offset = 0,
  }) {
    final store = branch?.trim().toUpperCase();
    final probe = purity?.trim();
    final from = dateFromKst?.trim();
    final to = dateToKst?.trim();
    final params = <String, dynamic>{};
    if (store != null && store.isNotEmpty && store != 'ALL') {
      params[ScrapLedgerRpc.branch] = store;
    } else {
      params[ScrapLedgerRpc.branch] = 'ALL';
    }
    return _reservationRpc(ScrapLedgerRpc.list, {
      ...params,
      if (probe != null && probe.isNotEmpty) ScrapLedgerRpc.purity: probe,
      ScrapLedgerRpc.filter: filter.trim().isEmpty ? 'all' : filter.trim(),
      if (from != null && from.isNotEmpty) ScrapLedgerRpc.dateFrom: from,
      if (to != null && to.isNotEmpty) ScrapLedgerRpc.dateTo: to,
      ScrapLedgerRpc.limit: limit,
      ScrapLedgerRpc.offset: offset,
    });
  }

  static DraftDeleteResult _parseDraftDeleteRpc(dynamic result) {
    if (result is Map) {
      final map = Map<String, dynamic>.from(result);
      final ok = map['ok'] == true;
      if (ok) return (ok: true, error: null);
      final message = map['error']?.toString().trim();
      return (
        ok: false,
        error: message == null || message.isEmpty
            ? 'Неизвестная ошибка сервера'
            : message,
      );
    }
    if (result == true) return (ok: true, error: null);
    return (ok: false, error: 'Неизвестный ответ сервера');
  }

  static bool _isMissingDeleteDraftProductRpc(PostgrestException error) {
    final message = error.message.toLowerCase();
    final code = error.code?.toLowerCase() ?? '';
    if (code == '42883' || message.contains('42883')) return true;
    if (message.contains('delete_draft_product') &&
        (message.contains('does not exist') || message.contains('could not find'))) {
      return true;
    }
    return message.contains('pgrst202');
  }

  @override
  Future<DraftDeleteResult> deleteDraftProduct({
    String? id,
    required String sku,
  }) async {
    final normalizedSku = sku.trim();
    final productId = id?.trim() ?? '';
    if (normalizedSku.isEmpty && productId.isEmpty) {
      return (ok: false, error: 'Укажите sku');
    }
    try {
      final params = <String, dynamic>{
        AdminOrdersRpc.adminEmailParam: AdminOrdersRpc.adminEmail,
        AdminCatalogRpc.skuParam: normalizedSku,
      };
      if (productId.isNotEmpty) {
        params[AdminCatalogRpc.draftProductIdParam] = productId;
      }
      final result = await _supabaseClient.rpc(
        AdminCatalogRpc.deleteDraftProduct,
        params: params,
      );
      return _parseDraftDeleteRpc(result);
    } on PostgrestException catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.deleteDraftProduct: $error');
      debugPrint('$stackTrace');
      if (_isMissingDeleteDraftProductRpc(error)) {
        try {
          final legacy = await _supabaseClient.rpc(
            AdminCatalogRpc.deleteDraftBySku,
            params: {
              AdminCatalogRpc.skuParam: normalizedSku,
              AdminOrdersRpc.adminEmailParam: AdminOrdersRpc.adminEmail,
            },
          );
          if (legacy == true) return (ok: true, error: null);
          return (
            ok: false,
            error:
                'Примените миграцию 035 в Supabase (delete_draft_product). '
                'Legacy-удаление по sku не удалось.',
          );
        } catch (fallbackError) {
          return (ok: false, error: fallbackError.toString());
        }
      }
      final detail = error.message.trim();
      return (
        ok: false,
        error: detail.isEmpty ? error.toString() : detail,
      );
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.deleteDraftProduct failed: $error');
      debugPrint('$stackTrace');
      return (ok: false, error: error.toString());
    }
  }

  /// Локализованное имя для колонки `products.name` (jsonb object).
  static Map<String, dynamic> _manualProductNameJson(String displayName) {
    final text = displayName.trim();
    if (text.isEmpty) {
      return <String, dynamic>{'ru': ''};
    }
    return <String, dynamic>{'ru': text, 'ko': text};
  }

  static void _logPostgrestInsertFailure(Object error, StackTrace stackTrace) {
    debugPrint('CloudDatabaseService.insertManualProduct failed: $error');
    if (error is PostgrestException) {
      debugPrint(
        'Supabase Error Details: ${error.message}, '
        'Hint: ${error.details}, Code: ${error.code}',
      );
    }
    debugPrint('$stackTrace');
  }

  @override
  Future<bool> insertManualProduct({
    required String sku,
    required String name,
    required String metalType,
    required double weightGrams,
    required int price,
    String? sizeInput,
    String gemInserts = '',
    String notes = '',
    String? productCategory,
    String? qrCodePayload,
    List<String> additionalImages = const [],
    bool isDraft = false,
    String? manufacturer,
    String? storeLocation,
  }) async {
    final normalizedSku = sku.trim();
    if (normalizedSku.isEmpty) return false;
    final priceKrw = roundKrwUpTo1000(price.clamp(0, 999999999));
    final displayName = name.trim();
    final categoryValue = (productCategory ?? displayName).trim();
    final metalLabel = metalType.trim();
    final gem = gemInserts.trim();
    try {
      // Never send `id` — Postgres generates UUID. Do not map SKU into uuid columns
      // (e.g. mis-typed `qr_code_payload`); POS falls back to `sku` when QR is null.
      final payload = <String, dynamic>{
        'sku': normalizedSku,
        'name': _manualProductNameJson(displayName),
        'description': <String, dynamic>{},
        'metal': metalLabel,
        'metal_type': metalLabel,
        'category': categoryValue.isEmpty ? 'manual' : categoryValue,
        'insert': gem,
        'weight_grams': weightGrams,
        'gem_inserts': gem,
        'notes': notes.trim(),
        'manufacturer': manufacturer?.trim() ?? '',
        'price': priceKrw,
        'sale_price': priceKrw,
        'old_price': priceKrw,
        'status': isDraft ? 'hidden' : 'active',
        ...productGalleryDbFieldsFromUrls(additionalImages),
      };
      final locValue = storeLocationToDatabaseValue(
        storeLocation ?? StoreLocationCode.unselected,
      );
      if (!isDraft && locValue == null) {
        payload['store_location'] = StoreLocationCode.icn;
      } else {
        payload['store_location'] = locValue;
      }
      payload['stock_quantity'] = isDraft ? 0 : 1;
      payload.addAll(productSizeDbFieldsFromInput(sizeInput ?? ''));
      final qr = qrCodePayload?.trim();
      if (qr != null && qr.isNotEmpty) {
        payload['qr_code_payload'] = qr;
      }
      final rpcResult = await _supabaseClient.rpc(
        AdminCatalogRpc.adminInsertManualProduct,
        params: {AdminCatalogRpc.draftPayloadParam: payload},
      );
      if (_manualProductUpdateRpcOk(rpcResult)) {
        return true;
      }
      final err = _manualProductUpdateRpcError(rpcResult);
      throw StateError(err ?? 'Не удалось добавить товар');
    } catch (error, stackTrace) {
      _logPostgrestInsertFailure(error, stackTrace);
      rethrow;
    }
  }

  static ManualProductUpdateOutcome _manualProductUpdateFail(String message) {
    return (ok: false, error: message);
  }

  static bool _manualProductUpdateRpcOk(dynamic result) {
    if (result is Map) {
      final map = Map<String, dynamic>.from(result);
      return map['ok'] == true;
    }
    return false;
  }

  static String? _manualProductUpdateRpcError(dynamic result) {
    if (result is Map) {
      final map = Map<String, dynamic>.from(result);
      if (map['ok'] == true) return null;
      final err = map['error']?.toString().trim();
      if (err != null && err.isNotEmpty) return err;
    }
    return 'Сервер отклонил обновление карточки';
  }

  @override
  Future<ManualProductUpdateOutcome> updateManualProduct({
    required String productId,
    required String sku,
    required String name,
    required String metalType,
    required double weightGrams,
    required int price,
    String? sizeInput,
    String gemInserts = '',
    String notes = '',
    String? productCategory,
    String? manufacturer,
    int? stockQuantity,
    String? storeLocation,
    bool writeStoreLocation = false,
  }) async {
    final normalizedSku = sku.trim();
    if (normalizedSku.isEmpty) {
      return _manualProductUpdateFail('Укажите SKU');
    }
    final priceKrw = roundKrwUpTo1000(price.clamp(0, 999999999));

    final displayName = name.trim();
    final categoryValue = (productCategory ?? displayName).trim();
    final metalLabel = metalType.trim();
    final gem = gemInserts.trim();
    final patch = <String, dynamic>{
      'name': _manualProductNameJson(displayName),
      'metal': metalLabel,
      'metal_type': metalLabel,
      'category': categoryValue.isEmpty ? 'manual' : categoryValue,
      'insert': gem,
      'weight_grams': weightGrams,
      'gem_inserts': gem,
      'notes': notes.trim(),
      'manufacturer': manufacturer?.trim() ?? '',
      'price': priceKrw,
      'sale_price': priceKrw,
      'old_price': priceKrw,
    };
    patch.addAll(productSizeDbFieldsFromInput(sizeInput ?? ''));
    if (stockQuantity != null) {
      patch['stock_quantity'] = stockQuantity.clamp(0, 999999);
    }
    if (writeStoreLocation) {
      patch['store_location'] = storeLocationToDatabaseValue(
        storeLocation ?? StoreLocationCode.unselected,
      );
    }

    final id = productId.trim();

    try {
      if (id.isNotEmpty) {
        final rpcResult = await _supabaseClient.rpc(
          AdminCatalogRpc.adminUpdateManualProduct,
          params: {
            AdminCatalogRpc.productIdParam: id,
            AdminCatalogRpc.draftPayloadParam: patch,
            AdminOrdersRpc.adminEmailParam: AdminOrdersRpc.adminEmail,
          },
        );
        if (_manualProductUpdateRpcOk(rpcResult)) {
          return (ok: true, error: null);
        }
        final rpcError = _manualProductUpdateRpcError(rpcResult);
        debugPrint(
          'CloudDatabaseService.updateManualProduct RPC declined: $rpcError',
        );
      }
    } catch (error, stackTrace) {
      debugPrint(
        'CloudDatabaseService.updateManualProduct RPC failed: $error',
      );
      debugPrint('$stackTrace');
    }

    try {
      if (id.isNotEmpty) {
        final rows = await _supabaseClient
            .from('products')
            .update(patch)
            .eq('id', id)
            .select('sku');
        if (rows.isNotEmpty) return (ok: true, error: null);
      }

      final rows = await _supabaseClient
          .from('products')
          .update(patch)
          .eq('sku', normalizedSku)
          .select('sku');
      if (rows.isNotEmpty) return (ok: true, error: null);
      return _manualProductUpdateFail(
        'Карточка не найдена или изменения не применены',
      );
    } on PostgrestException catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.updateManualProduct failed: $error');
      debugPrint('$stackTrace');
      final message = error.message.trim();
      return _manualProductUpdateFail(
        message.isEmpty
            ? 'Supabase отклонил обновление карточки'
            : message,
      );
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.updateManualProduct failed: $error');
      debugPrint('$stackTrace');
      return _manualProductUpdateFail('Ошибка обновления: $error');
    }
  }

  @override
  Future<bool> updateProductNotesBySku(String sku, String notes) async {
    final normalizedSku = sku.trim();
    if (normalizedSku.isEmpty) return false;
    try {
      final rows = await _supabaseClient
          .from('products')
          .update({'notes': notes.trim()})
          .eq('sku', normalizedSku)
          .select('sku');
      return rows.isNotEmpty;
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.updateProductNotesBySku failed: $error');
      debugPrint('$stackTrace');
      return false;
    }
  }

  @override
  Future<bool> updateProductNotesById(String id, String notes) async {
    final productId = id.trim();
    if (productId.isEmpty) return false;
    try {
      final rows = await _supabaseClient
          .from('products')
          .update({'notes': notes.trim()})
          .eq('id', productId)
          .select('id');
      return rows.isNotEmpty;
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.updateProductNotesById failed: $error');
      debugPrint('$stackTrace');
      return false;
    }
  }

  static const _productImagesBucket = 'product-images';
  static const _productImagesFolder = 'products';
  static const _productImageMaxSidePx = 1600;
  static const _productImageWebpContentType = 'image/webp';

  static String _safeStorageSku(String sku) => safeStorageSku(sku);

  static String _gallerySlotStorageSuffix(int slotIndex) {
    if (slotIndex <= 0) return '';
    return '_$slotIndex';
  }

  static String _productGalleryObjectPath(String safeSku, int slotIndex) {
    return '$_productImagesFolder/$safeSku${_gallerySlotStorageSuffix(slotIndex)}.webp';
  }

  Future<Map<String, dynamic>?> _adminProductGalleryContextBySku(String sku) async {
    try {
      final result = await _supabaseClient.rpc(
        AdminCatalogRpc.adminGetProductGalleryContextBySku,
        params: {
          AdminCatalogRpc.skuParam: sku,
          AdminOrdersRpc.adminEmailParam: AdminOrdersRpc.adminEmail,
        },
      );
      if (result is! Map) return null;
      final map = Map<String, dynamic>.from(result);
      if (map['ok'] != true) return null;
      return map;
    } catch (error, stackTrace) {
      debugPrint(
        'CloudDatabaseService._adminProductGalleryContextBySku failed: $error',
      );
      debugPrint('$stackTrace');
      return null;
    }
  }

  Future<Map<String, dynamic>?> _adminProductGalleryContextById(
    String productId,
  ) async {
    final id = productId.trim();
    if (id.isEmpty) return null;
    try {
      final result = await _supabaseClient.rpc(
        AdminCatalogRpc.adminGetProductGalleryContextById,
        params: {
          AdminCatalogRpc.productIdParam: id,
          AdminOrdersRpc.adminEmailParam: AdminOrdersRpc.adminEmail,
        },
      );
      if (result is! Map) return null;
      final map = Map<String, dynamic>.from(result);
      if (map['ok'] != true) return null;
      return map;
    } catch (error, stackTrace) {
      debugPrint(
        'CloudDatabaseService._adminProductGalleryContextById failed: $error',
      );
      debugPrint('$stackTrace');
      return null;
    }
  }

  static List<dynamic> _gallerySlotsToRpcParam(List<String?> slots) {
    final normalized = productGallerySlotsToRpcJson(slots);
    return normalized
        .map((url) {
          final trimmed = url?.trim() ?? '';
          return trimmed.isEmpty ? null : trimmed;
        })
        .toList();
  }

  Future<bool> _adminSetProductGallerySlots(
    String productId,
    List<String?> gallerySlots,
  ) async {
    try {
      final result = await _supabaseClient.rpc(
        AdminCatalogRpc.adminSetProductGallerySlots,
        params: {
          AdminCatalogRpc.productIdParam: productId,
          AdminCatalogRpc.gallerySlotsParam: _gallerySlotsToRpcParam(gallerySlots),
          AdminOrdersRpc.adminEmailParam: AdminOrdersRpc.adminEmail,
        },
      );
      return result == true;
    } catch (error, stackTrace) {
      debugPrint(
        'CloudDatabaseService._adminSetProductGallerySlots failed: $error',
      );
      debugPrint('$stackTrace');
      return false;
    }
  }

  Future<bool> _adminSetProductAdditionalImages(
    String productId,
    List<String> additionalImages,
  ) async {
    try {
      final result = await _supabaseClient.rpc(
        AdminCatalogRpc.adminSetProductAdditionalImages,
        params: {
          AdminCatalogRpc.productIdParam: productId,
          AdminCatalogRpc.additionalImagesParam: additionalImages,
          AdminOrdersRpc.adminEmailParam: AdminOrdersRpc.adminEmail,
        },
      );
      return result == true;
    } catch (error, stackTrace) {
      debugPrint(
        'CloudDatabaseService._adminSetProductAdditionalImages failed: $error',
      );
      debugPrint('$stackTrace');
      return false;
    }
  }

  /// JPEG/PNG с picker → WebP (как [sync.js] / sharp для bucket `product-images`).
  static Uint8List? _productImageBytesAsWebp(Uint8List raw) {
    try {
      final decoded = img.decodeImage(raw);
      if (decoded == null) return null;

      final oriented = img.bakeOrientation(decoded);
      final w = oriented.width;
      final h = oriented.height;
      img.Image toEncode = oriented;
      if (w > _productImageMaxSidePx || h > _productImageMaxSidePx) {
        final scale = _productImageMaxSidePx / (w > h ? w : h);
        toEncode = img.copyResize(
          oriented,
          width: (w * scale).round(),
          height: (h * scale).round(),
          interpolation: img.Interpolation.linear,
        );
      }

      return Uint8List.fromList(img.encodeWebP(toEncode));
    } catch (e) {
      debugPrint('CloudDatabaseService._productImageBytesAsWebp failed: $e');
      return null;
    }
  }

  static Uint8List _requireProductImageWebpBytes(Uint8List raw) {
    final webp = _productImageBytesAsWebp(raw);
    if (webp == null || webp.isEmpty) {
      throw StateError(
        'Не удалось сжать фото в WebP. Выберите другое изображение (JPEG/PNG).',
      );
    }
    return webp;
  }

  static const _scrapIntakeImagesPrefix = 'scrap-intake';

  @override
  Future<String?> uploadScrapMetalIntakePhoto({
    required Uint8List bytes,
    required String contentType,
  }) async {
    if (bytes.isEmpty) return null;
    try {
      final uploadBytes = _requireProductImageWebpBytes(bytes);
      const uploadMime = _productImageWebpContentType;
      final stamp = DateTime.now().microsecondsSinceEpoch;
      final objectPath = '$_scrapIntakeImagesPrefix/scrap_$stamp.webp';
      await _supabaseClient.storage.from(_productImagesBucket).uploadBinary(
            objectPath,
            uploadBytes,
            fileOptions: FileOptions(contentType: uploadMime, upsert: false),
          );
      return _supabaseClient.storage
          .from(_productImagesBucket)
          .getPublicUrl(objectPath);
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.uploadScrapMetalIntakePhoto failed: $error');
      debugPrint('$stackTrace');
      return null;
    }
  }

  @override
  Future<String?> uploadProductGallerySlotImage({
    required String productId,
    required String sku,
    required int slotIndex,
    required Uint8List bytes,
    required String contentType,
  }) async {
    final normalizedSku = sku.trim();
    final id = productId.trim();
    if (bytes.isEmpty) {
      throw StateError('Пустой файл');
    }
    if (id.isEmpty) {
      throw StateError('RPC: не указан productId');
    }
    if (normalizedSku.isEmpty) {
      throw StateError('RPC: не указан SKU');
    }
    if (slotIndex < 0 || slotIndex >= ProductItem.maxGalleryImages) {
      throw StateError('RPC: недопустимый индекс слота $slotIndex');
    }

    try {
      final existing = await _adminProductGalleryContextById(id);
      if (existing == null) {
        throw StateError(
          'RPC: admin_get_product_gallery_context_by_id недоступен '
          '(примените миграцию 058 или проверьте права)',
        );
      }

      final uploadBytes = _requireProductImageWebpBytes(bytes);
      const uploadMime = _productImageWebpContentType;
      final safeSku = _safeStorageSku(normalizedSku);
      final objectPath = _productGalleryObjectPath(safeSku, slotIndex);
      final ts = DateTime.now().millisecondsSinceEpoch;

      try {
        await _supabaseClient.storage.from(_productImagesBucket).uploadBinary(
              objectPath,
              uploadBytes,
              fileOptions: FileOptions(
                contentType: uploadMime,
                upsert: true,
              ),
            );
      } on StorageException catch (e) {
        throw StateError('Storage: ${e.message}');
      }

      var publicUrl =
          _supabaseClient.storage.from(_productImagesBucket).getPublicUrl(objectPath);
      if (publicUrl.contains('?')) {
        publicUrl = '${publicUrl.split('?').first}?v=$ts';
      } else {
        publicUrl = '$publicUrl?v=$ts';
      }
      if (publicUrl.trim().isEmpty) {
        throw StateError('Storage: пустой public URL после загрузки');
      }

      final slots = productGallerySlotsFromRow({
        'gallery_slots': existing['gallery_slots'],
        'image_url': existing['image_url'],
        'additional_images': existing['additional_images'],
      });
      slots[slotIndex] = publicUrl;

      final saved = await _adminSetProductGallerySlots(id, slots);
      if (!saved) {
        throw StateError(
          'RPC: admin_set_product_gallery_slots вернул false '
          '(примените миграцию 058)',
        );
      }
      return publicUrl;
    } on StateError {
      rethrow;
    } catch (e, stackTrace) {
      debugPrint('CloudDatabaseService.uploadProductGallerySlotImage failed: $e');
      debugPrint('$stackTrace');
      throw StateError('Загрузка фото: $e');
    }
  }

  @override
  Future<String?> uploadProductAdditionalImage({
    required String sku,
    required Uint8List bytes,
    required String contentType,
    String? productId,
    int? slotIndex,
  }) async {
    final normalizedSku = sku.trim();
    if (normalizedSku.isEmpty || bytes.isEmpty) {
      return null;
    }

    final resolvedId = productId?.trim();
    Map<String, dynamic>? ctx;
    if (resolvedId != null && resolvedId.isNotEmpty) {
      ctx = await _adminProductGalleryContextById(resolvedId);
    } else {
      ctx = await _adminProductGalleryContextBySku(normalizedSku);
    }
    if (ctx == null) return null;

    final id = ctx['id']?.toString().trim() ?? '';
    if (id.isEmpty) return null;

    var targetSlot = slotIndex;
    if (targetSlot == null) {
      final slots = parseGallerySlotsJson(ctx['gallery_slots']);
      targetSlot = firstEmptyGallerySlotIndex(slots);
      if (targetSlot == null) return null;
    }

    return uploadProductGallerySlotImage(
      productId: id,
      sku: normalizedSku,
      slotIndex: targetSlot,
      bytes: bytes,
      contentType: contentType,
    );
  }

  @override
  Future<Map<String, dynamic>?> fetchProductMediaFieldsByProductId(
    String productId,
  ) async {
    final id = productId.trim();
    if (id.isEmpty) return null;
    try {
      final ctx = await _adminProductGalleryContextById(id);
      if (ctx == null) return null;
      return {
        'id': ctx['id'],
        'sku': ctx['sku'],
        'gallery_slots': ctx['gallery_slots'],
        'additional_images': ctx['additional_images'],
        'image_url': ctx['image_url'],
      };
    } catch (error, stackTrace) {
      debugPrint(
        'CloudDatabaseService.fetchProductMediaFieldsByProductId failed: $error',
      );
      debugPrint('$stackTrace');
      return null;
    }
  }

  @override
  Future<Map<String, dynamic>?> fetchProductRowForLabel({
    String? productId,
    String? sku,
  }) async {
    final id = productId?.trim() ?? '';
    if (id.isNotEmpty) {
      try {
        final row = await _supabaseClient
            .from('products')
            .select(_labelProductRowColumns)
            .eq('id', id)
            .maybeSingle();
        if (row != null) {
          return Map<String, dynamic>.from(row);
        }
      } catch (error, stackTrace) {
        debugPrint(
          'CloudDatabaseService.fetchProductRowForLabel by id failed: $error',
        );
        debugPrint('$stackTrace');
      }
    }

    final normalizedSku = sku?.trim() ?? '';
    if (normalizedSku.isEmpty) return null;
    try {
      final row = await _supabaseClient
          .from('products')
          .select(_labelProductRowColumns)
          .eq('sku', normalizedSku)
          .order('updated_at', ascending: false)
          .limit(1)
          .maybeSingle();
      if (row == null) return null;
      return Map<String, dynamic>.from(row);
    } catch (error, stackTrace) {
      debugPrint(
        'CloudDatabaseService.fetchProductRowForLabel by sku failed: $error',
      );
      debugPrint('$stackTrace');
      return null;
    }
  }

  @override
  Future<Map<String, dynamic>?> fetchProductRowForLabelBySku(String sku) =>
      fetchProductRowForLabel(sku: sku);

  @override
  Future<List<Map<String, dynamic>>> listShowroomLabelPrintIndex({
    String? storeLocation,
  }) async {
    const pageSize = 1000;
    final loc = storeLocation?.trim().toUpperCase();
    final all = <Map<String, dynamic>>[];
    try {
      var offset = 0;
      for (;;) {
        var query = _supabaseClient
            .from('products')
            .select('id, sku, store_location')
            .eq('status', 'active')
            .gt('stock_quantity', 0);
        if (loc == 'ANS' || loc == 'ICN') {
          query = query.eq('store_location', loc!);
        }
        final rows = await query
            .order('sku', ascending: true)
            .range(offset, offset + pageSize - 1);
        if (rows.isEmpty) break;
        for (final row in rows) {
          all.add(Map<String, dynamic>.from(row));
        }
        if (rows.length < pageSize) break;
        offset += pageSize;
      }
      return all;
    } catch (error, stackTrace) {
      debugPrint(
        'CloudDatabaseService.listShowroomLabelPrintIndex failed: $error',
      );
      debugPrint('$stackTrace');
      return all;
    }
  }

  @override
  Future<List<Map<String, dynamic>>> fetchProductRowsForLabelByIds(
    List<String> productIds,
  ) async {
    final ids = productIds
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList();
    if (ids.isEmpty) return const [];

    final byId = <String, Map<String, dynamic>>{};
    const chunkSize = 200;
    try {
      for (var i = 0; i < ids.length; i += chunkSize) {
        final chunk = ids.sublist(
          i,
          i + chunkSize > ids.length ? ids.length : i + chunkSize,
        );
        final rows = await _supabaseClient
            .from('products')
            .select(_labelProductRowColumns)
            .inFilter('id', chunk);
        for (final row in rows) {
          final map = Map<String, dynamic>.from(row);
          final id = map['id']?.toString().trim() ?? '';
          if (id.isNotEmpty) byId[id] = map;
        }
      }
      return [
        for (final id in ids)
          if (byId.containsKey(id)) byId[id]!,
      ];
    } catch (error, stackTrace) {
      debugPrint(
        'CloudDatabaseService.fetchProductRowsForLabelByIds failed: $error',
      );
      debugPrint('$stackTrace');
      return const [];
    }
  }

  @override
  Future<Map<String, dynamic>?> fetchProductMediaFieldsBySku(String sku) async {
    final normalizedSku = sku.trim();
    if (normalizedSku.isEmpty) return null;
    try {
      final ctx = await _adminProductGalleryContextBySku(normalizedSku);
      if (ctx == null) return null;
      return {
        'additional_images': ctx['additional_images'],
        'image_url': ctx['image_url'],
        'gallery_slots': ctx['gallery_slots'],
      };
    } catch (error, stackTrace) {
      debugPrint(
        'CloudDatabaseService.fetchProductMediaFieldsBySku failed: $error',
      );
      debugPrint('$stackTrace');
      return null;
    }
  }

  static List<String> _stringListFromDynamicJson(Object? raw) {
    if (raw is! List) return const [];
    return mergeUniqueGalleryUrls(
      raw.map((e) => e.toString()),
    );
  }

  Future<ProductGallerySkuLookup> _findProductGalleryLookupBySkuRpc(
    String sku,
  ) async {
    final trimmed = sku.trim();
    if (trimmed.isEmpty) {
      return (
        images: const <String>[],
        sourceGallerySlots: List<String?>.filled(kProductGallerySlotCount, null),
      );
    }
    try {
      final result = await _supabaseClient.rpc(
        AdminCatalogRpc.findProductImagesBySku,
        params: {AdminCatalogRpc.skuParam: trimmed},
      );
      if (result is! Map) {
        return (
          images: const <String>[],
          sourceGallerySlots: List<String?>.filled(kProductGallerySlotCount, null),
        );
      }
      final map = Map<String, dynamic>.from(result);
      if (map['ok'] != true) {
        return (
          images: const <String>[],
          sourceGallerySlots: List<String?>.filled(kProductGallerySlotCount, null),
        );
      }
      final images = _stringListFromDynamicJson(map['images']);
      final slots = parseGallerySlotsJson(map['gallery_slots']);
      return (images: images, sourceGallerySlots: slots);
    } catch (error, stackTrace) {
      debugPrint(
        'CloudDatabaseService._findProductGalleryLookupBySkuRpc failed: $error',
      );
      debugPrint('$stackTrace');
      return (
        images: const <String>[],
        sourceGallerySlots: List<String?>.filled(kProductGallerySlotCount, null),
      );
    }
  }

  Future<ProductGallerySkuLookup> _findProductGalleryLookupBySkuDirectSelect(
    String sku,
  ) async {
    final needle = normalizeProductSku(sku);
    if (needle.isEmpty) {
      return (
        images: const <String>[],
        sourceGallerySlots: List<String?>.filled(kProductGallerySlotCount, null),
      );
    }
    try {
      final trimmed = sku.trim();
      final escaped = trimmed.replaceAll('%', r'\%').replaceAll('_', r'\_');
      final rows = await _supabaseClient
          .from('products')
          .select('id, sku, image_url, additional_images, gallery_slots, updated_at')
          .ilike('sku', '%$escaped%')
          .order('updated_at', ascending: false);
      if (rows.isEmpty) {
        return (
          images: const <String>[],
          sourceGallerySlots: List<String?>.filled(kProductGallerySlotCount, null),
        );
      }
      final matching = <Map<String, dynamic>>[];
      for (final row in rows) {
        final map = Map<String, dynamic>.from(row);
        if (normalizeProductSku(map['sku']?.toString() ?? '') != needle) {
          continue;
        }
        matching.add(map);
      }
      if (matching.isEmpty) {
        return (
          images: const <String>[],
          sourceGallerySlots: List<String?>.filled(kProductGallerySlotCount, null),
        );
      }
      final images = mergeGalleryUrlsFromProductRows(matching);
      final slots = productGallerySlotsFromRow(matching.first);
      return (images: images, sourceGallerySlots: slots);
    } catch (error, stackTrace) {
      debugPrint(
        'CloudDatabaseService._findProductGalleryLookupBySkuDirectSelect failed: $error',
      );
      debugPrint('$stackTrace');
      return (
        images: const <String>[],
        sourceGallerySlots: List<String?>.filled(kProductGallerySlotCount, null),
      );
    }
  }

  ProductGallerySkuLookup _lookupGalleryFromCatalogRows(
    String sku,
    Iterable<Map<String, dynamic>> catalogRows,
  ) {
    final trimmed = sku.trim();
    final needle = normalizeProductSku(trimmed);
    if (needle.isEmpty) {
      return (
        images: const <String>[],
        sourceGallerySlots: List<String?>.filled(kProductGallerySlotCount, null),
      );
    }
    final images = findGalleryUrlsInCatalogRows(trimmed, catalogRows);
    Map<String, dynamic>? primary;
    for (final row in catalogRows) {
      if (normalizeProductSku(row['sku']?.toString() ?? '') != needle) {
        continue;
      }
      primary = row;
      break;
    }
    final slots = primary == null
        ? List<String?>.filled(kProductGallerySlotCount, null)
        : productGallerySlotsFromRow(primary);
    return (images: images, sourceGallerySlots: slots);
  }

  @override
  Future<ProductGallerySkuLookup> findProductGalleryLookupBySku(
    String sku, {
    Iterable<Map<String, dynamic>>? catalogRows,
  }) async {
    final trimmed = sku.trim();
    if (trimmed.isEmpty) {
      return (
        images: const <String>[],
        sourceGallerySlots: List<String?>.filled(kProductGallerySlotCount, null),
      );
    }

    if (catalogRows != null) {
      final fromCatalog = _lookupGalleryFromCatalogRows(trimmed, catalogRows);
      if (fromCatalog.images.isNotEmpty) return fromCatalog;
    }

    final fromRpc = await _findProductGalleryLookupBySkuRpc(trimmed);
    if (fromRpc.images.isNotEmpty) return fromRpc;

    final media = await fetchProductMediaFieldsBySku(trimmed);
    if (media != null) {
      final fromMedia = productGalleryImageUrls(media);
      if (fromMedia.isNotEmpty) {
        return (
          images: fromMedia,
          sourceGallerySlots: productGallerySlotsFromRow(media),
        );
      }
    }

    return _findProductGalleryLookupBySkuDirectSelect(trimmed);
  }

  @override
  Future<List<String>> findProductImagesBySku(
    String sku, {
    Iterable<Map<String, dynamic>>? catalogRows,
  }) async {
    final lookup = await findProductGalleryLookupBySku(
      sku,
      catalogRows: catalogRows,
    );
    return lookup.images;
  }

  @override
  Future<bool> updateProductGallerySlotsByProductId({
    required String productId,
    required List<String?> gallerySlots,
  }) async {
    final id = productId.trim();
    if (id.isEmpty) return false;
    try {
      return await _adminSetProductGallerySlots(
        id,
        productGallerySlotsToRpcJson(gallerySlots),
      );
    } catch (error, stackTrace) {
      debugPrint(
        'CloudDatabaseService.updateProductGallerySlotsByProductId failed: $error',
      );
      debugPrint('$stackTrace');
      return false;
    }
  }

  @override
  Future<bool> updateProductGalleryByProductId({
    required String productId,
    required List<String> additionalImages,
  }) async {
    final id = productId.trim();
    if (id.isEmpty) return false;
    final nextImages = additionalImages
        .map((url) => url.trim())
        .where((url) => url.isNotEmpty)
        .take(ProductItem.maxGalleryImages)
        .toList();
    try {
      return await _adminSetProductAdditionalImages(id, nextImages);
    } catch (error, stackTrace) {
      debugPrint(
        'CloudDatabaseService.updateProductGalleryByProductId failed: $error',
      );
      debugPrint('$stackTrace');
      return false;
    }
  }

  static ProductDeleteResult _parseProductDeleteRpc(dynamic result) {
    if (result is Map) {
      final map = Map<String, dynamic>.from(result);
      if (map['ok'] == true) {
        return (
          ok: true,
          id: map['id']?.toString(),
          sku: map['sku']?.toString(),
          transfersRemoved: (map['transfers_removed'] as num?)?.toInt() ?? 0,
          error: null,
        );
      }
      final message = map['error']?.toString().trim();
      return (
        ok: false,
        id: null,
        sku: null,
        transfersRemoved: 0,
        error: message == null || message.isEmpty ? 'Ошибка сервера' : message,
      );
    }
    return (
      ok: false,
      id: null,
      sku: null,
      transfersRemoved: 0,
      error: 'Неизвестный ответ сервера',
    );
  }

  @override
  Future<ProductDeleteResult> deleteProductPermanently(String productId) async {
    final id = productId.trim();
    if (id.isEmpty) {
      return (
        ok: false,
        id: null,
        sku: null,
        transfersRemoved: 0,
        error: 'Пустой id',
      );
    }
    try {
      final result = await _supabaseClient.rpc(
        AdminCatalogRpc.deleteProductPermanently,
        params: {
          AdminCatalogRpc.productIdParam: id,
          AdminOrdersRpc.adminEmailParam: AdminOrdersRpc.adminEmail,
        },
      );
      return _parseProductDeleteRpc(result);
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.deleteProductPermanently failed: $error');
      debugPrint('$stackTrace');
      return (
        ok: false,
        id: null,
        sku: null,
        transfersRemoved: 0,
        error: error.toString(),
      );
    }
  }

  @override
  Future<bool> markProductSoldByProductId(String productId) async {
    final id = productId.trim();
    if (id.isEmpty) return false;
    try {
      final result = await _supabaseClient.rpc(
        AdminCatalogRpc.markProductSoldManual,
        params: {
          AdminCatalogRpc.productIdParam: id,
          AdminOrdersRpc.adminEmailParam: AdminOrdersRpc.adminEmail,
        },
      );
      if (result is bool) return result;
      if (result is Map) {
        final ok = result['ok'];
        if (ok is bool) return ok;
      }
      return result == true;
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.markProductSoldByProductId failed: $error');
      debugPrint('$stackTrace');
      return false;
    }
  }

  @override
  Future<AdminPosArchiveResult> archiveAdminPosSale({
    required List<Map<String, dynamic>> lines,
    required String sellerName,
    required String paymentMethod,
    String? sellerCode,
    Map<String, dynamic>? scrapTradeInPayload,
    int? tradeInNetCashDeltaKrw,
    int? tradeInScrapTotalKrw,
  }) async {
    if (lines.isEmpty) {
      return AdminPosArchiveResult.failure(
        const AdminPosSaleException(
          AdminPosSaleFailure.validation,
          message: 'Корзина пуста',
        ),
      );
    }
    final seller = sellerName.trim();
    final payment = paymentMethod.trim();
    final code = sellerCode?.trim();
    if (seller.isEmpty || payment.isEmpty) {
      return AdminPosArchiveResult.failure(
        const AdminPosSaleException(
          AdminPosSaleFailure.validation,
          message: 'Укажите продавца и способ оплаты',
        ),
      );
    }

    try {
      final params = <String, dynamic>{
        AdminCatalogRpc.posSaleLinesParam: lines,
        AdminCatalogRpc.posSellerNameParam: seller,
        AdminCatalogRpc.posPaymentMethodParam: payment,
      };
      if (code != null && code.isNotEmpty) {
        params[AdminCatalogRpc.posSellerCodeParam] = code;
      }
      if (scrapTradeInPayload != null && scrapTradeInPayload.isNotEmpty) {
        params[AdminCatalogRpc.posScrapPayloadParam] = scrapTradeInPayload;
        if (tradeInNetCashDeltaKrw != null) {
          params[AdminCatalogRpc.posTradeInNetDeltaParam] = tradeInNetCashDeltaKrw;
        }
        if (tradeInScrapTotalKrw != null) {
          params[AdminCatalogRpc.posTradeInScrapTotalParam] =
              tradeInScrapTotalKrw;
        }
      }
      final result = await _supabaseClient.rpc(
        AdminCatalogRpc.archiveAdminPosSale,
        params: params,
      );
      if (result == null || result == true) {
        return AdminPosArchiveResult.success();
      }
      final map = _rpcJsonMap(result);
      final ok = map['ok'] == true || map['success'] == true;
      if (!ok && map['raw'] == true) {
        return AdminPosArchiveResult.success();
      }
      if (!ok) {
        final message = map['error']?.toString() ?? map['message']?.toString();
        final failure = AdminPosSaleException.classify(
          message ?? 'rpc_failed',
          rpcMessage: message,
        );
        return AdminPosArchiveResult.failure(
          AdminPosSaleException(failure, message: message),
        );
      }
      final orderId = map['order_id']?.toString();
      return AdminPosArchiveResult.success(orderId: orderId);
    } on PostgrestException catch (error) {
      debugPrint('CloudDatabaseService.archiveAdminPosSale: $error');
      final failure = AdminPosSaleException.classify(error, rpcMessage: error.message);
      return AdminPosArchiveResult.failure(
        AdminPosSaleException(failure, message: error.message),
      );
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.archiveAdminPosSale failed: $error');
      debugPrint('$stackTrace');
      final failure = AdminPosSaleException.classify(error);
      return AdminPosArchiveResult.failure(AdminPosSaleException(failure));
    }
  }

  Future<Map<String, dynamic>> _reservationRpc(
    String fn,
    Map<String, dynamic> params,
  ) async {
    try {
      final result = await _supabaseClient.rpc(fn, params: params);
      return _rpcJsonMap(result);
    } on PostgrestException catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.$fn: $error');
      debugPrint('$stackTrace');
      return {'ok': false, 'error': error.message};
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.$fn failed: $error');
      debugPrint('$stackTrace');
      return {'ok': false, 'error': error.toString()};
    }
  }

  @override
  Future<Map<String, dynamic>> createReservation({
    required List<Map<String, dynamic>> lines,
    required int totalAmountKrw,
    required int depositKrw,
    required String paymentMethod,
    required String branch,
    required String sellerName,
    required String customerName,
    required String customerPhone,
    required DateTime expiresAt,
    String? sellerCode,
    String? comment,
  }) {
    final note = comment?.trim();
    final code = sellerCode?.trim();
    return _reservationRpc(ReservationRpc.create, {
      ReservationRpc.lines: lines,
      ReservationRpc.totalAmount: totalAmountKrw,
      ReservationRpc.deposit: depositKrw,
      ReservationRpc.paymentMethod: paymentMethod.trim(),
      ReservationRpc.branch: branch.trim(),
      ReservationRpc.sellerName: sellerName.trim(),
      ReservationRpc.customerName: customerName.trim(),
      ReservationRpc.customerPhone: customerPhone.trim(),
      ReservationRpc.expiresAt: expiresAt.toUtc().toIso8601String(),
      if (note != null && note.isNotEmpty) ReservationRpc.comment: note,
      if (code != null && code.isNotEmpty) ReservationRpc.sellerCode: code,
    });
  }

  @override
  Future<Map<String, dynamic>> payReservationBalance({
    required String reservationId,
    required int paymentAmountKrw,
    required String paymentMethod,
    required String branch,
    required String sellerName,
    String? sellerCode,
  }) {
    final code = sellerCode?.trim();
    return _reservationRpc(ReservationRpc.payBalance, {
      ReservationRpc.reservationId: reservationId.trim(),
      ReservationRpc.paymentAmount: paymentAmountKrw,
      ReservationRpc.paymentMethod: paymentMethod.trim(),
      ReservationRpc.branch: branch.trim(),
      ReservationRpc.sellerName: sellerName.trim(),
      if (code != null && code.isNotEmpty) ReservationRpc.sellerCode: code,
    });
  }

  @override
  Future<Map<String, dynamic>> cancelReservation({
    required String reservationId,
    required bool refundDeposit,
    String? refundMethod,
    String? branch,
    String? sellerName,
    String? sellerCode,
  }) {
    final method = refundMethod?.trim();
    final store = branch?.trim();
    final seller = sellerName?.trim();
    final code = sellerCode?.trim();
    return _reservationRpc(ReservationRpc.cancel, {
      ReservationRpc.reservationId: reservationId.trim(),
      ReservationRpc.refundDeposit: refundDeposit,
      if (method != null && method.isNotEmpty) ReservationRpc.refundMethod: method,
      if (store != null && store.isNotEmpty) ReservationRpc.branch: store,
      if (seller != null && seller.isNotEmpty) ReservationRpc.sellerName: seller,
      if (code != null && code.isNotEmpty) ReservationRpc.sellerCode: code,
    });
  }

  @override
  Future<Map<String, dynamic>> listReservations({
    String filter = 'active',
    String? search,
    String? branch,
    int limit = 50,
    int offset = 0,
  }) {
    final query = search?.trim();
    final store = branch?.trim();
    return _reservationRpc(ReservationRpc.list, {
      ReservationRpc.filter: filter,
      if (query != null && query.isNotEmpty) ReservationRpc.search: query,
      if (store != null && store.isNotEmpty) ReservationRpc.branch: store,
      ReservationRpc.limit: limit,
      ReservationRpc.offset: offset,
    });
  }

  @override
  Future<Map<String, dynamic>> getActiveReservationsCount({String? branch}) {
    final store = branch?.trim();
    return _reservationRpc(ReservationRpc.activeCount, {
      if (store != null && store.isNotEmpty) ReservationRpc.branch: store,
    });
  }

  @override
  Future<Map<String, dynamic>> getShiftCashSummary({
    required String dateFrom,
    required String dateTo,
    String branch = 'ALL',
    String? sellerName,
  }) {
    final seller = sellerName?.trim();
    return _reservationRpc(ReservationRpc.shiftCash, {
      ReservationRpc.dateFrom: dateFrom,
      ReservationRpc.dateTo: dateTo,
      ReservationRpc.branch: branch.trim().isEmpty ? 'ALL' : branch.trim(),
      if (seller != null && seller.isNotEmpty) ReservationRpc.sellerName: seller,
    });
  }

  static Map<String, dynamic> _rpcJsonMap(dynamic result) {
    if (result is Map) return Map<String, dynamic>.from(result);
    return {'ok': result == true, 'raw': result};
  }

  static List<Map<String, dynamic>> _parseTransferRpcList(dynamic response) {
    if (response is! List) return const [];
    return response
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList();
  }

  @override
  Future<Map<String, dynamic>> createProductTransferById({
    required String productId,
    required String toStore,
    required String senderCode,
    String? notes,
  }) async {
    try {
      final result = await _supabaseClient.rpc(
        TransferRpc.createProductTransferById,
        params: {
          TransferRpc.productIdParam: productId.trim(),
          ScrapMetalRpc.toStoreParam: toStore.trim().toUpperCase(),
          ScrapMetalRpc.senderCodeParam: senderCode.trim().toUpperCase(),
          if (notes != null && notes.trim().isNotEmpty)
            TransferRpc.notesParam: notes.trim(),
        },
      );
      return _rpcJsonMap(result);
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.createProductTransferById failed: $error');
      debugPrint('$stackTrace');
      return {'ok': false, 'error': error.toString()};
    }
  }

  @override
  Future<Map<String, dynamic>> completeProductTransferById({
    required String transferId,
    required String receiverCode,
  }) async {
    try {
      final result = await _supabaseClient.rpc(
        TransferRpc.completeProductTransferById,
        params: {
          TransferRpc.transferIdParam: transferId.trim(),
          ScrapMetalRpc.receiverCodeParam: receiverCode.trim().toUpperCase(),
        },
      );
      return _rpcJsonMap(result);
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.completeProductTransferById failed: $error');
      debugPrint('$stackTrace');
      return {'ok': false, 'error': error.toString()};
    }
  }

  @override
  Future<Map<String, dynamic>> cancelProductTransferById({
    required String transferId,
    required String actorCode,
  }) async {
    try {
      final result = await _supabaseClient.rpc(
        TransferRpc.cancelProductTransferById,
        params: {
          TransferRpc.transferIdParam: transferId.trim(),
          TransferRpc.actorCodeParam: actorCode.trim().toUpperCase(),
        },
      );
      return _rpcJsonMap(result);
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.cancelProductTransferById failed: $error');
      debugPrint('$stackTrace');
      return {'ok': false, 'error': error.toString()};
    }
  }

  @override
  Future<List<Map<String, dynamic>>> listProductTransfers({
    String? status,
    String? store,
  }) async {
    try {
      final params = <String, dynamic>{};
      final st = status?.trim();
      final loc = store?.trim().toUpperCase();
      if (st != null && st.isNotEmpty && st != 'all') {
        params[TransferRpc.statusParam] = st;
      }
      if (loc != null && loc.isNotEmpty && loc != 'ALL') {
        params[TransferRpc.storeParam] = loc;
      }
      final response = await _supabaseClient.rpc(
        TransferRpc.listProductTransfers,
        params: params.isEmpty ? null : params,
      );
      return _parseTransferRpcList(response);
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.listProductTransfers failed: $error');
      debugPrint('$stackTrace');
      return const [];
    }
  }

  @override
  Future<int> countProductTransfersInTransit({String? storeFilter}) async {
    try {
      var query = _supabaseClient
          .from('product_transfers')
          .select('id')
          .eq('status', 'in_transit');
      final toStore = storeFilter?.trim().toUpperCase();
      if (toStore != null && toStore.isNotEmpty && toStore != 'ALL') {
        query = query.eq('to_store', toStore);
      }
      final rows = await query;
      return rows.length;
    } catch (error, stackTrace) {
      debugPrint(
        'CloudDatabaseService.countProductTransfersInTransit failed: $error',
      );
      debugPrint('$stackTrace');
      return 0;
    }
  }

  @override
  Future<Map<String, dynamic>> sendDraftsBatchToAnsan({
    required String actorCode,
  }) async {
    try {
      final result = await _supabaseClient.rpc(
        TransferRpc.sendDraftsBatchToAnsan,
        params: {TransferRpc.actorCodeParam: actorCode.trim().toUpperCase()},
      );
      return _rpcJsonMap(result);
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.sendDraftsBatchToAnsan failed: $error');
      debugPrint('$stackTrace');
      return {'ok': false, 'error': error.toString()};
    }
  }

  @override
  Future<Map<String, dynamic>> sendDraftsToAnsanByIds({
    required String actorCode,
    required List<String> productIds,
  }) async {
    final ids = productIds
        .map((id) => id.trim())
        .where((id) => id.isNotEmpty)
        .toList(growable: false);
    if (ids.isEmpty) {
      return {'ok': false, 'error': 'Пустой список id'};
    }
    try {
      final result = await _supabaseClient.rpc(
        TransferRpc.sendDraftsToAnsanByIds,
        params: {
          TransferRpc.actorCodeParam: actorCode.trim().toUpperCase(),
          TransferRpc.draftProductIdsParam: ids,
        },
      );
      return _rpcJsonMap(result);
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.sendDraftsToAnsanByIds failed: $error');
      debugPrint('$stackTrace');
      return {'ok': false, 'error': error.toString()};
    }
  }

  @override
  Future<Map<String, dynamic>> initiateScrapTransfer({
    required String intakeId,
    required String toStore,
    required String senderCode,
  }) async {
    try {
      final result = await _supabaseClient.rpc(
        ScrapMetalRpc.initiateScrapTransfer,
        params: {
          ScrapMetalRpc.intakeIdParam: intakeId.trim(),
          ScrapMetalRpc.toStoreParam: toStore.trim().toUpperCase(),
          ScrapMetalRpc.senderCodeParam: senderCode.trim().toUpperCase(),
        },
      );
      return _rpcJsonMap(result);
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.initiateScrapTransfer failed: $error');
      debugPrint('$stackTrace');
      return {'ok': false, 'error': error.toString()};
    }
  }

  @override
  Future<Map<String, dynamic>> completeScrapTransfer({
    required String intakeId,
    required String receiverCode,
  }) async {
    try {
      final result = await _supabaseClient.rpc(
        ScrapMetalRpc.completeScrapTransfer,
        params: {
          ScrapMetalRpc.intakeIdParam: intakeId.trim(),
          ScrapMetalRpc.receiverCodeParam: receiverCode.trim().toUpperCase(),
        },
      );
      return _rpcJsonMap(result);
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.completeScrapTransfer failed: $error');
      debugPrint('$stackTrace');
      return {'ok': false, 'error': error.toString()};
    }
  }

  @override
  Future<Map<String, dynamic>> initiateScrapTransferBatch({
    required List<String> intakeIds,
    required String initiatedBy,
  }) async {
    try {
      final result = await _supabaseClient.rpc(
        ScrapMetalRpc.initiateScrapTransferBatch,
        params: {
          ScrapMetalRpc.intakeIdsParam: intakeIds.map((e) => e.trim()).toList(),
          ScrapMetalRpc.initiatedByParam: initiatedBy.trim().toUpperCase(),
        },
      );
      return _rpcJsonMap(result);
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.initiateScrapTransferBatch failed: $error');
      debugPrint('$stackTrace');
      return {'ok': false, 'error': error.toString()};
    }
  }

  @override
  Future<Map<String, dynamic>> completeScrapTransferBatch({
    required List<String> intakeIds,
    required String receivedBy,
  }) async {
    try {
      final result = await _supabaseClient.rpc(
        ScrapMetalRpc.completeScrapTransferBatch,
        params: {
          ScrapMetalRpc.intakeIdsParam: intakeIds.map((e) => e.trim()).toList(),
          ScrapMetalRpc.receivedByParam: receivedBy.trim().toUpperCase(),
        },
      );
      return _rpcJsonMap(result);
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.completeScrapTransferBatch failed: $error');
      debugPrint('$stackTrace');
      return {'ok': false, 'error': error.toString()};
    }
  }

  @override
  Future<Map<String, dynamic>> cancelScrapTransfer({required String intakeId}) async {
    try {
      final result = await _supabaseClient.rpc(
        ScrapMetalRpc.cancelScrapTransfer,
        params: {ScrapMetalRpc.intakeIdParam: intakeId.trim()},
      );
      return _rpcJsonMap(result);
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.cancelScrapTransfer failed: $error');
      debugPrint('$stackTrace');
      return {'ok': false, 'error': error.toString()};
    }
  }

  static const _posProductSelect =
      'id, sku, name, description, metal, metal_type, weight_grams, '
      'size_value, gem_inserts, insert, notes, sale_price, old_price, '
      'discount_percent, category, qr_code_payload, store_location, status, '
      'stock_quantity, image_url, images, gallery_slots, available_sizes';

  @override
  Future<Map<String, dynamic>?> fetchProductByQrPayload(String qrPayload) async {
    return fetchProductRowForPosLookup(qrPayload);
  }

  @override
  Future<Map<String, dynamic>?> fetchProductRowForPosLookup(String payload) async {
    final raw = payload.trim();
    if (raw.isEmpty) return null;
    try {
      final byId = await _supabaseClient
          .from('products')
          .select(_posProductSelect)
          .eq('id', raw)
          .maybeSingle();
      if (byId != null) {
        return Map<String, dynamic>.from(byId);
      }

      if (JewelryQrParser.isUuidPayload(raw)) {
        final byQr = await _supabaseClient
            .from('products')
            .select(_posProductSelect)
            .eq('qr_code_payload', raw)
            .maybeSingle();
        if (byQr != null) {
          return Map<String, dynamic>.from(byQr);
        }
      }

      final bySku = await _supabaseClient
          .from('products')
          .select(_posProductSelect)
          .ilike('sku', raw)
          .limit(1);
      if (bySku.isNotEmpty) {
        return Map<String, dynamic>.from(bySku.first);
      }
      return null;
    } catch (error, stackTrace) {
      debugPrint(
        'CloudDatabaseService.fetchProductRowForPosLookup failed: $error',
      );
      debugPrint('$stackTrace');
      return null;
    }
  }

  @override
  Future<List<Map<String, dynamic>>> listPosUserCartItems() async {
    final uid = _supabaseClient.auth.currentUser?.id;
    if (uid == null) return const [];
    try {
      final rows = await _supabaseClient
          .from('pos_user_cart_items')
          .select('product_id, discount_percent, sort_order')
          .eq('user_id', uid)
          .order('sort_order');
      return rows.map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.listPosUserCartItems failed: $error');
      debugPrint('$stackTrace');
      return const [];
    }
  }

  @override
  Future<void> upsertPosUserCartItem({
    required String productId,
    required int discountPercent,
    required int sortOrder,
  }) async {
    final uid = _supabaseClient.auth.currentUser?.id;
    if (uid == null) return;
    try {
      await _supabaseClient.from('pos_user_cart_items').upsert(
        {
          'user_id': uid,
          'product_id': productId,
          'discount_percent': discountPercent,
          'sort_order': sortOrder,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        },
        onConflict: 'user_id,product_id',
      );
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.upsertPosUserCartItem failed: $error');
      debugPrint('$stackTrace');
    }
  }

  @override
  Future<void> removePosUserCartItem(String productId) async {
    final uid = _supabaseClient.auth.currentUser?.id;
    if (uid == null) return;
    try {
      await _supabaseClient
          .from('pos_user_cart_items')
          .delete()
          .eq('user_id', uid)
          .eq('product_id', productId);
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.removePosUserCartItem failed: $error');
      debugPrint('$stackTrace');
    }
  }

  @override
  Future<void> updatePosUserCartItemDiscount({
    required String productId,
    required int discountPercent,
  }) async {
    final uid = _supabaseClient.auth.currentUser?.id;
    if (uid == null) return;
    try {
      await _supabaseClient
          .from('pos_user_cart_items')
          .update({
            'discount_percent': discountPercent,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('user_id', uid)
          .eq('product_id', productId);
    } catch (error, stackTrace) {
      debugPrint(
        'CloudDatabaseService.updatePosUserCartItemDiscount failed: $error',
      );
      debugPrint('$stackTrace');
    }
  }

  @override
  Future<void> clearPosUserCartRemote() async {
    final uid = _supabaseClient.auth.currentUser?.id;
    if (uid == null) return;
    try {
      await _supabaseClient.rpc('pos_user_cart_clear');
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.clearPosUserCartRemote failed: $error');
      debugPrint('$stackTrace');
    }
  }

  @override
  Future<Map<String, dynamic>?> fetchActiveInventorySession() async {
    try {
      final row = await _supabaseClient
          .from('inventory_sessions')
          .select()
          .eq('status', 'active')
          .maybeSingle();
      if (row == null) return null;
      return Map<String, dynamic>.from(row);
    } catch (error, stackTrace) {
      debugPrint(
        'CloudDatabaseService.fetchActiveInventorySession failed: $error',
      );
      debugPrint('$stackTrace');
      return null;
    }
  }

  @override
  Future<String?> startInventorySession({
    required String branchScope,
    required String starterName,
  }) async {
    try {
      final id = await _supabaseClient.rpc(
        'inventory_start_session',
        params: {
          'p_branch_scope': branchScope.trim().toUpperCase(),
          'p_starter_name': starterName.trim(),
        },
      );
      return id?.toString();
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.startInventorySession failed: $error');
      debugPrint('$stackTrace');
      return null;
    }
  }

  @override
  Future<Map<String, dynamic>> recordInventoryScan({
    required String sessionId,
    required String rawPayload,
    required String scannerName,
  }) async {
    try {
      final result = await _supabaseClient.rpc(
        'inventory_record_scan',
        params: {
          'p_session_id': sessionId,
          'p_raw_payload': rawPayload,
          'p_scanner_name': scannerName,
        },
      );
      if (result is Map) {
        return Map<String, dynamic>.from(result);
      }
      return {'ok': false, 'error': 'unexpected_response'};
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.recordInventoryScan failed: $error');
      debugPrint('$stackTrace');
      return {'ok': false, 'error': error.toString()};
    }
  }

  @override
  Future<Map<String, dynamic>> completeInventorySession(String sessionId) async {
    try {
      final result = await _supabaseClient.rpc(
        'inventory_complete_session',
        params: {'p_session_id': sessionId},
      );
      if (result is Map) {
        return Map<String, dynamic>.from(result);
      }
      return {'ok': false, 'error': 'unexpected_response'};
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.completeInventorySession failed: $error');
      debugPrint('$stackTrace');
      return {'ok': false, 'error': error.toString()};
    }
  }

  @override
  Future<Map<String, dynamic>> cancelInventorySession(String sessionId) async {
    try {
      final result = await _supabaseClient.rpc(
        'inventory_cancel_session',
        params: {'p_session_id': sessionId},
      );
      if (result is Map) {
        return Map<String, dynamic>.from(result);
      }
      return {'ok': false, 'error': 'unexpected_response'};
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.cancelInventorySession failed: $error');
      debugPrint('$stackTrace');
      return {'ok': false, 'error': error.toString()};
    }
  }

  @override
  Future<List<Map<String, dynamic>>> listCompletedInventorySessions({
    int limit = 40,
  }) async {
    try {
      final rows = await _supabaseClient
          .from('inventory_sessions')
          .select()
          .eq('status', 'completed')
          .order('completed_at', ascending: false)
          .limit(limit);
      return rows.map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (error, stackTrace) {
      debugPrint(
        'CloudDatabaseService.listCompletedInventorySessions failed: $error',
      );
      debugPrint('$stackTrace');
      return const [];
    }
  }

  @override
  Future<List<Map<String, dynamic>>> listInventorySessionScans(
    String sessionId,
  ) async {
    try {
      final rows = await _supabaseClient
          .from('inventory_session_scans')
          .select()
          .eq('session_id', sessionId)
          .order('created_at', ascending: false);
      return rows.map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (error, stackTrace) {
      debugPrint(
        'CloudDatabaseService.listInventorySessionScans failed: $error',
      );
      debugPrint('$stackTrace');
      return const [];
    }
  }

  @override
  Future<Map<String, dynamic>> processPosQrSale({
    required String qrPayload,
    required String sellerCode,
    required int discountPercent,
    required int deliveryFeeKrw,
    required int saleTotalKrw,
  }) async {
    try {
      final result = await _supabaseClient.rpc(
        SellerPosRpc.processPosQrSale,
        params: {
          SellerPosRpc.targetQrParam: qrPayload.trim(),
          SellerPosRpc.sellerCodeParam: sellerCode.trim(),
          SellerPosRpc.discountPercentParam: discountPercent,
          SellerPosRpc.deliveryFeeParam: deliveryFeeKrw,
          SellerPosRpc.saleTotalParam: saleTotalKrw,
        },
      );
      return _rpcJsonMap(result);
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.processPosQrSale failed: $error');
      debugPrint('$stackTrace');
      return {'ok': false, 'error': error.toString()};
    }
  }

  @override
  Future<Map<String, dynamic>> initiateProductTransfer({
    required String qrPayload,
    required String sellerCode,
    required String toLocation,
  }) async {
    try {
      final result = await _supabaseClient.rpc(
        SellerPosRpc.initiateProductTransfer,
        params: {
          SellerPosRpc.targetQrParam: qrPayload.trim(),
          SellerPosRpc.sellerCodeParam: sellerCode.trim(),
          SellerPosRpc.toLocationParam: toLocation.trim().toUpperCase(),
        },
      );
      return _rpcJsonMap(result);
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.initiateProductTransfer failed: $error');
      debugPrint('$stackTrace');
      return {'ok': false, 'error': error.toString()};
    }
  }

  @override
  Future<Map<String, dynamic>> completeProductTransfer({
    required String qrPayload,
    required String receiverCode,
  }) async {
    try {
      final result = await _supabaseClient.rpc(
        SellerPosRpc.completeProductTransfer,
        params: {
          SellerPosRpc.targetQrParam: qrPayload.trim(),
          SellerPosRpc.receiverCodeParam: receiverCode.trim(),
        },
      );
      return _rpcJsonMap(result);
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.completeProductTransfer failed: $error');
      debugPrint('$stackTrace');
      return {'ok': false, 'error': error.toString()};
    }
  }

  static String? _rpcDateOnly(DateTime? value) {
    if (value == null) return null;
    final y = value.year.toString().padLeft(4, '0');
    final m = value.month.toString().padLeft(2, '0');
    final d = value.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  @override
  Future<List<Map<String, dynamic>>> searchSoldProducts({
    String? sku,
    double? weight,
    int? daysLimit,
    DateTime? dateFrom,
    DateTime? dateTo,
  }) async {
    final trimmedSku = sku?.trim();
    final skuParam =
        (trimmedSku == null || trimmedSku.isEmpty) ? null : trimmedSku;

    try {
      final response = await _supabaseClient.rpc(
        CatalogFacetedRpc.searchSoldProducts,
        params: {
          CatalogFacetedRpc.soldSearchSkuParam: skuParam,
          CatalogFacetedRpc.soldSearchWeightParam: weight,
          CatalogFacetedRpc.soldSearchDaysParam: daysLimit,
          CatalogFacetedRpc.soldSearchDateFromParam: _rpcDateOnly(dateFrom),
          CatalogFacetedRpc.soldSearchDateToParam: _rpcDateOnly(dateTo),
        },
      );
      return _mapRpcRows(response);
    } on PostgrestException catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.searchSoldProducts failed: $error');
      debugPrint('$stackTrace');
      final hint = error.message.trim();
      final detail = error.details?.toString().trim();
      throw SoldProductsSearchException(
        hint.isEmpty
            ? 'Поиск продаж недоступен. Примените миграцию 033 в Supabase.'
            : 'Поиск продаж: $hint${detail != null && detail.isNotEmpty ? ' ($detail)' : ''}',
      );
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.searchSoldProducts failed: $error');
      debugPrint('$stackTrace');
      throw SoldProductsSearchException('Поиск продаж: $error');
    }
  }

  @override
  Future<Map<String, dynamic>> processProductReturn(String sku) async {
    final normalized = sku.trim();
    if (normalized.isEmpty) {
      throw StateError('SKU пустой');
    }
    try {
      final result = await _supabaseClient.rpc(
        AdminCatalogRpc.processProductReturnManual,
        params: {
          AdminCatalogRpc.skuParam: normalized,
          AdminOrdersRpc.adminEmailParam: AdminOrdersRpc.adminEmail,
        },
      );
      final map = _rpcJsonMap(result);
      final ok = map['ok'] == true;
      if (!ok) {
        final err = map['error']?.toString() ?? 'unknown';
        throw StateError(_returnErrorMessage(err, normalized));
      }
      return map;
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.processProductReturn failed: $error');
      debugPrint('$stackTrace');
      rethrow;
    }
  }

  static String _returnErrorMessage(String code, String sku) {
    return switch (code) {
      'empty_sku' => 'SKU пустой',
      'forbidden' => 'Нет прав на возврат',
      'product_not_found' => 'Товар $sku не найден',
      'product_not_sold' => 'Товар $sku не в статусе продан',
      'sale_not_found' => 'Запись продажи для $sku не найдена',
      'already_returned' => 'Возврат для $sku уже оформлен',
      _ => 'Возврат не выполнен: $code',
    };
  }

  @override
  Future<bool> isSellerStaffActive(String staffCode) async {
    final code = staffCode.trim().toUpperCase();
    if (code.isEmpty) return false;
    try {
      final row = await _supabaseClient
          .from('sellers')
          .select('promo_code, is_active')
          .eq('promo_code', code)
          .maybeSingle();
      if (row == null) return false;
      return row['is_active'] as bool? ?? false;
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.isSellerStaffActive failed: $error');
      debugPrint('$stackTrace');
      return false;
    }
  }

  @override
  Future<String> resolveSellerHomeShiftStore(String staffCode) async {
    final code = staffCode.trim().toUpperCase();
    if (code.isEmpty) return StoreLocationCode.icn;
    Map<String, dynamic>? row;
    try {
      row = await _supabaseClient
          .from('sellers')
          .select('name, home_store_location')
          .eq('promo_code', code)
          .maybeSingle();
    } catch (error) {
      debugPrint(
        'CloudDatabaseService.resolveSellerHomeShiftStore (home_store_location): $error',
      );
      try {
        row = await _supabaseClient
            .from('sellers')
            .select('name')
            .eq('promo_code', code)
            .maybeSingle();
      } catch (fallbackError, stackTrace) {
        debugPrint(
          'CloudDatabaseService.resolveSellerHomeShiftStore failed: $fallbackError',
        );
        debugPrint('$stackTrace');
        return StoreLocationCode.icn;
      }
    }
    if (row == null) return StoreLocationCode.icn;
    final fromColumn = normalizeStoreLocationCode(
      storeLocation: row['home_store_location']?.toString(),
    );
    if (fromColumn == StoreLocationCode.icn ||
        fromColumn == StoreLocationCode.ans) {
      return fromColumn;
    }
    return _inferSellerHomeStoreFromName(row['name']?.toString() ?? '');
  }

  static String _inferSellerHomeStoreFromName(String name) {
    final lower = name.trim().toLowerCase();
    if (lower.isEmpty) return StoreLocationCode.icn;
    if (lower.contains('ансан') ||
        lower.contains('ansan') ||
        RegExp(r'\bans\b').hasMatch(lower)) {
      return StoreLocationCode.ans;
    }
    if (lower.contains('люд')) {
      return StoreLocationCode.ans;
    }
    return StoreLocationCode.icn;
  }

  @override
  Future<List<Map<String, dynamic>>> fetchInboundProductTransfers(
    String toStore,
  ) async {
    final store = toStore.trim().toUpperCase();
    if (store.isEmpty) return const [];
    try {
      final rows = await _supabaseClient
          .from('product_transfers')
          .select(
            'id, sku, qr_code_payload, from_store, to_store, status, '
            'sender_code, weight_grams, metal_type',
          )
          .eq('to_store', store)
          .inFilter('status', ['in_transit', 'pending', 'sent', 'В пути']);
      return rows.map((row) => Map<String, dynamic>.from(row)).toList();
    } catch (error, stackTrace) {
      debugPrint(
        'CloudDatabaseService.fetchInboundProductTransfers failed: $error',
      );
      debugPrint('$stackTrace');
      return const [];
    }
  }

  @override
  Future<String?> startStaffShift(String staffCode) async {
    final code = staffCode.trim().toUpperCase();
    if (code.isEmpty) return null;
    try {
      final row = await _supabaseClient
          .from('staff_shifts')
          .insert({
            'staff_code': code,
            'status': 'На работе',
          })
          .select('id')
          .single();
      return row['id']?.toString();
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.startStaffShift failed: $error');
      debugPrint('$stackTrace');
      return null;
    }
  }

  @override
  Future<bool> endStaffShift(String shiftId) async {
    final id = shiftId.trim();
    if (id.isEmpty) return false;
    try {
      final rows = await _supabaseClient
          .from('staff_shifts')
          .update({'status': 'Ушла'})
          .eq('id', id)
          .select('id');
      return rows.isNotEmpty;
    } catch (error, stackTrace) {
      debugPrint('CloudDatabaseService.endStaffShift failed: $error');
      debugPrint('$stackTrace');
      return false;
    }
  }
}
