import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/database_service.dart';

/// Глобальное состояние сезонного оформления витрины.
class SeasonalThemeController extends ChangeNotifier {
  SeasonalThemeController({
    required DatabaseService database,
    required SharedPreferences prefs,
  })  : _database = database,
        _prefs = prefs,
        _isNewYearThemeEnabled =
            prefs.getBool(newYearThemePrefsKey) ?? false;

  static const String newYearThemePrefsKey = 'new_year_theme_enabled';

  final DatabaseService _database;
  final SharedPreferences _prefs;

  bool _isNewYearThemeEnabled;

  bool get isNewYearThemeEnabled => _isNewYearThemeEnabled;

  Future<void> initialize() async {
    await _refreshFromCloud();
  }

  Future<void> _refreshFromCloud() async {
    try {
      final remote = await _database.fetchNewYearThemeEnabled();
      if (remote == _isNewYearThemeEnabled) return;
      _isNewYearThemeEnabled = remote;
      await _prefs.setBool(newYearThemePrefsKey, remote);
      notifyListeners();
    } catch (error, stackTrace) {
      debugPrint('SeasonalThemeController._refreshFromCloud failed: $error');
      debugPrint('$stackTrace');
    }
  }

  Future<void> setNewYearThemeEnabled(bool value) async {
    if (_isNewYearThemeEnabled == value) return;
    _isNewYearThemeEnabled = value;
    notifyListeners();
    await _prefs.setBool(newYearThemePrefsKey, value);
    try {
      await _database.setNewYearThemeEnabled(value);
    } catch (error, stackTrace) {
      debugPrint('SeasonalThemeController.setNewYearThemeEnabled RPC failed: $error');
      debugPrint('$stackTrace');
    }
  }

  Future<void> toggle() => setNewYearThemeEnabled(!_isNewYearThemeEnabled);
}

class SeasonalThemeScope extends InheritedNotifier<SeasonalThemeController> {
  const SeasonalThemeScope({
    super.key,
    required SeasonalThemeController controller,
    required super.child,
  }) : super(notifier: controller);

  static SeasonalThemeController of(BuildContext context) {
    final scope =
        context.dependOnInheritedWidgetOfExactType<SeasonalThemeScope>();
    assert(scope != null, 'SeasonalThemeScope не найден в дереве виджетов');
    return scope!.notifier!;
  }

  static SeasonalThemeController? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<SeasonalThemeScope>()
        ?.notifier;
  }

  static bool isNewYear(BuildContext context) =>
      maybeOf(context)?.isNewYearThemeEnabled ?? false;
}