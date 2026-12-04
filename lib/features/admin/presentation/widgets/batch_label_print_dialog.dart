import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/services/database_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../printing/application/label_print_service.dart';
import '../../../printing/domain/jewelry_label_data.dart';

const int _kBatchLabelChunkSize = 250;

enum _BatchLabelBranch { all, ansan, incheon }

/// Массовая печать этикеток гантельки (60×12 mm) по активной витрине.
class BatchLabelPrintDialog extends StatefulWidget {
  const BatchLabelPrintDialog({super.key, required this.database});

  final DatabaseService database;

  static Future<void> show(
    BuildContext context, {
    required DatabaseService database,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => BatchLabelPrintDialog(database: database),
    );
  }

  @override
  State<BatchLabelPrintDialog> createState() => _BatchLabelPrintDialogState();
}

class _BatchLabelPrintDialogState extends State<BatchLabelPrintDialog> {
  _BatchLabelBranch _branch = _BatchLabelBranch.all;
  bool _loadingIndex = true;
  bool _printing = false;
  String? _error;

  List<Map<String, dynamic>> _ansan = const [];
  List<Map<String, dynamic>> _incheon = const [];
  List<Map<String, dynamic>> _all = const [];
  List<Map<String, dynamic>> _activeIndex = const [];
  int? _selectedBatchStart;

  @override
  void initState() {
    super.initState();
    unawaited(_reloadIndex());
  }

  Future<void> _reloadIndex() async {
    setState(() {
      _loadingIndex = true;
      _error = null;
      _selectedBatchStart = null;
    });
    try {
      final results = await Future.wait([
        widget.database.listShowroomLabelPrintIndex(storeLocation: 'ANS'),
        widget.database.listShowroomLabelPrintIndex(storeLocation: 'ICN'),
        widget.database.listShowroomLabelPrintIndex(),
      ]);
      if (!mounted) return;
      setState(() {
        _ansan = results[0];
        _incheon = results[1];
        _all = results[2];
        _activeIndex = _indexForBranch(_branch);
        _loadingIndex = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loadingIndex = false;
      });
    }
  }

  List<Map<String, dynamic>> _indexForBranch(_BatchLabelBranch branch) =>
      switch (branch) {
        _BatchLabelBranch.ansan => _ansan,
        _BatchLabelBranch.incheon => _incheon,
        _BatchLabelBranch.all => _all,
      };

  List<({int start, int end})> _batchRanges(int total) {
    if (total <= 0) return const [];
    final ranges = <({int start, int end})>[];
    for (var start = 1; start <= total; start += _kBatchLabelChunkSize) {
      final end = (start + _kBatchLabelChunkSize - 1).clamp(1, total);
      ranges.add((start: start, end: end));
    }
    return ranges;
  }

  Future<void> _runPrint({int? batchStartInclusive, int? batchEndInclusive}) async {
    final index = _activeIndex;
    if (index.isEmpty) return;

    final start = batchStartInclusive ?? 1;
    final end = batchEndInclusive ?? index.length;
    final slice = index.sublist(
      (start - 1).clamp(0, index.length),
      end.clamp(0, index.length),
    );
    if (slice.isEmpty) return;

    setState(() => _printing = true);
    try {
      final ids = [
        for (final row in slice)
          row['id']?.toString().trim() ?? '',
      ].where((id) => id.isNotEmpty).toList();

      final rows = await widget.database.fetchProductRowsForLabelByIds(ids);
      if (rows.isEmpty) {
        throw StateError('Не удалось загрузить карточки для печати');
      }

      final labels = [
        for (final row in rows) JewelryLabelData.fromProductMap(row),
      ];

      await const LabelPrintService().printSystemPdfBatch(labels);
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Ошибка печати: $e')),
      );
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final total = _activeIndex.length;
    final ranges = _batchRanges(total);

    return AlertDialog(
      title: const Text('Печать бирок'),
      content: SizedBox(
        width: 420,
        child: _loadingIndex
            ? const SizedBox(
                height: 120,
                child: Center(child: CircularProgressIndicator()),
              )
            : SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_error != null) ...[
                      Text(
                        _error!,
                        style: AppTypography.productMeta().copyWith(
                          color: AppColors.saleRed,
                        ),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton(
                        onPressed: _printing ? null : _reloadIndex,
                        child: const Text('Повторить загрузку'),
                      ),
                      const SizedBox(height: 12),
                    ],
                    Text('Филиал', style: AppTypography.caption(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    SegmentedButton<_BatchLabelBranch>(
                      segments: [
                        ButtonSegment(
                          value: _BatchLabelBranch.ansan,
                          label: Text('Ансан (${_ansan.length} шт.)'),
                        ),
                        ButtonSegment(
                          value: _BatchLabelBranch.incheon,
                          label: Text('Инчхон (${_incheon.length} шт.)'),
                        ),
                        ButtonSegment(
                          value: _BatchLabelBranch.all,
                          label: Text('Все филиалы (${_all.length} шт.)'),
                        ),
                      ],
                      selected: {_branch},
                      onSelectionChanged: _printing
                          ? null
                          : (set) {
                              setState(() {
                                _branch = set.first;
                                _activeIndex = _indexForBranch(set.first);
                                _selectedBatchStart = null;
                              });
                            },
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Партия печати (по $_kBatchLabelChunkSize шт.)',
                      style: AppTypography.caption(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    if (ranges.isEmpty)
                      Text(
                        'Нет активных позиций для выбранного филиала',
                        style: AppTypography.productMeta(),
                      )
                    else
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final range in ranges)
                            ChoiceChip(
                              label: Text('${range.start}–${range.end}'),
                              selected: _selectedBatchStart == range.start,
                              onSelected: _printing
                                  ? null
                                  : (_) => setState(
                                        () => _selectedBatchStart = range.start,
                                      ),
                            ),
                        ],
                      ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: _printing || total == 0 || _selectedBatchStart == null
                          ? null
                          : () {
                              final range = ranges.firstWhere(
                                (r) => r.start == _selectedBatchStart,
                              );
                              unawaited(
                                _runPrint(
                                  batchStartInclusive: range.start,
                                  batchEndInclusive: range.end,
                                ),
                              );
                            },
                      icon: _printing
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.print_outlined),
                      label: Text(
                        _selectedBatchStart == null
                            ? 'Выберите партию'
                            : 'Печатать выбранную партию',
                      ),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _printing || total == 0
                          ? null
                          : () => unawaited(_runPrint()),
                      icon: const Icon(Icons.print),
                      label: Text('Печатать весь список сразу ($total шт.)'),
                    ),
                  ],
                ),
              ),
      ),
      actions: [
        TextButton(
          onPressed: _printing ? null : () => Navigator.of(context).pop(),
          child: const Text('Закрыть'),
        ),
      ],
    );
  }
}