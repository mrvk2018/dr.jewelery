import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/utils/store_location_utils.dart';

/// Магазин смены продавца (ICN / ANS) на календарный день и код сотрудника.
abstract final class SellerShiftStoreSession {
  static const _storeSuffix = '_store_v1';
  static const _dateSuffix = '_date_v1';

  static String _prefsPrefix(String staffCode) =>
      'dj_seller_shift_${staffCode.trim().toUpperCase()}';

  static String _todayKey() {
    final now = DateTime.now();
    final y = now.year.toString().padLeft(4, '0');
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static String? _normalizeStore(String? raw) {
    final code = raw?.trim().toUpperCase();
    if (code == StoreLocationCode.icn || code == StoreLocationCode.ans) {
      return code;
    }
    return null;
  }

  static Future<String?> loadConfirmedStoreForToday(String staffCode) async {
    final code = staffCode.trim().toUpperCase();
    if (code.isEmpty) return null;
    final prefs = await SharedPreferences.getInstance();
    final prefix = _prefsPrefix(code);
    final savedDate = prefs.getString('$prefix$_dateSuffix');
    if (savedDate != _todayKey()) return null;
    return _normalizeStore(prefs.getString('$prefix$_storeSuffix'));
  }

  static Future<bool> isConfirmedForToday(String staffCode) async {
    return (await loadConfirmedStoreForToday(staffCode)) != null;
  }

  static Future<void> saveConfirmedStore(
    String staffCode,
    String storeCode,
  ) async {
    final staff = staffCode.trim().toUpperCase();
    final store = _normalizeStore(storeCode);
    if (staff.isEmpty || store == null) return;
    final prefs = await SharedPreferences.getInstance();
    final prefix = _prefsPrefix(staff);
    await prefs.setString('$prefix$_dateSuffix', _todayKey());
    await prefs.setString('$prefix$_storeSuffix', store);
  }

  static Future<void> clearForStaff(String staffCode) async {
    final staff = staffCode.trim().toUpperCase();
    if (staff.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final prefix = _prefsPrefix(staff);
    await prefs.remove('$prefix$_dateSuffix');
    await prefs.remove('$prefix$_storeSuffix');
  }
}