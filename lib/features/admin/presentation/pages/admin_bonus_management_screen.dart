import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/services/database_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../features/cart/application/cart_controller.dart';
import '../../../../shared/models/bonus_and_promo_stats.dart';

/// Настройки лимита списания бонусов и акции «первые 50 подписчиков».
class AdminBonusManagementScreen extends StatefulWidget {
  const AdminBonusManagementScreen({super.key, this.database});

  final DatabaseService? database;

  @override
  State<AdminBonusManagementScreen> createState() =>
      _AdminBonusManagementScreenState();
}

class _AdminBonusManagementScreenState extends State<AdminBonusManagementScreen> {
  late final DatabaseService _database =
      widget.database ?? DatabaseService.create();

  final _percentController = TextEditingController(text: '8');
  final _promoLimitController = TextEditingController(text: '50');
  final _promoAmountController = TextEditingController(text: '50000');

  BonusAndPromoStats _stats = BonusAndPromoStats.defaults;
  bool _promoEnabled = true;
  bool _loading = true;
  bool _savingSettings = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_reload());
  }

  @override
  void dispose() {
    _percentController.dispose();
    _promoLimitController.dispose();
    _promoAmountController.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final stats = await _database.getBonusAndPromoStats();
      if (!mounted) return;
      setState(() {
        _stats = stats;
        _promoEnabled = stats.promoFirstSubscribersEnabled;
        _percentController.text = _formatPercent(stats.bonusCheckoutMaxPercent);
        _promoLimitController.text = '${stats.promoFirstSubscribersLimit}';
        _promoAmountController.text = '${stats.promoFirstSubscribersAmount}';
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString();
      });
    }
  }

  static String _formatPercent(double value) {
    if (value % 1 == 0) return value.toInt().toString();
    return value.toStringAsFixed(1);
  }

  double? _parsePercent() {
    final raw = _percentController.text.replaceAll(',', '.').trim();
    final v = double.tryParse(raw);
    if (v == null || v < 0 || v > 100) return null;
    return v;
  }

  int? _parsePositiveInt(TextEditingController c) {
    final v = int.tryParse(c.text.trim());
    if (v == null || v < 0) return null;
    return v;
  }

  Future<void> _saveBonusSettings() async {
    final percent = _parsePercent();
    final limit = _parsePositiveInt(_promoLimitController);
    final amount = _parsePositiveInt(_promoAmountController);
    if (percent == null || limit == null || amount == null) {
      _showSnack('Проверьте поля: процент 0–100, лимит и сумма ≥ 0');
      return;
    }
    setState(() => _savingSettings = true);
    try {
      await _database.updateBonusAndPromoSettings(
        bonusCheckoutMaxPercent: percent,
        promoFirstSubscribersEnabled: _promoEnabled,
        promoFirstSubscribersLimit: limit,
        promoFirstSubscribersAmount: amount,
      );
      await CartController.refreshBonusCheckoutSettings(_database);
      if (!mounted) return;
      await _reload();
      _showSnack('Настройки сохранены');
    } catch (error) {
      if (mounted) _showSnack('Ошибка: $error');
    } finally {
      if (mounted) setState(() => _savingSettings = false);
    }
  }

  void _showSnack(String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    final claimed = _stats.promoFirstSubscribersClaimed;
    final limit = _stats.promoFirstSubscribersLimit;
    final progress = limit <= 0 ? 0.0 : (claimed / limit).clamp(0.0, 1.0);

    return RefreshIndicator(
      onRefresh: _reload,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Управление бонусами', style: AppTypography.heading(fontSize: 22)),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: AppTypography.caption(color: Colors.red.shade700)),
          ],
          const SizedBox(height: 16),
          _AdminCard(
            title: 'Ограничение оплаты бонусами (%)',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _percentController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                  ],
                  decoration: const InputDecoration(
                    labelText: 'Максимальный % списания бонусов',
                    suffixText: '%',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _savingSettings ? null : _saveBonusSettings,
                  child: _savingSettings
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Сохранить'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _AdminCard(
            title: 'Акция «50 000 ₩ первым 50 подписчикам»',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Акция Вкл / Выкл'),
                  value: _promoEnabled,
                  onChanged: (v) => setState(() => _promoEnabled = v),
                ),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _promoLimitController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Лимит участников',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: _promoAmountController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Сумма бонуса (KRW)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                LinearProgressIndicator(value: progress, minHeight: 8),
                const SizedBox(height: 8),
                Text(
                  'Выдано: $claimed из $limit • Осталось: ${_stats.promoFirstSubscribersRemaining}',
                  style: AppTypography.productMeta(),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _savingSettings ? null : _saveBonusSettings,
                  child: const Text('Сохранить'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AdminCard extends StatelessWidget {
  const _AdminCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: AppColors.cardBackground,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: AppTypography.heading(fontSize: 17)),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}