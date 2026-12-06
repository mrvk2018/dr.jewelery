import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';
import '../utils/hid_russian_keyboard_layout.dart';

/// Потоковый QR-сканер: опционально камера + HID-клавиатура (USB/BT 2D).
class UniversalQrScannerSheet extends StatefulWidget {
  const UniversalQrScannerSheet({
    super.key,
    required this.onScan,
    this.title = 'Сканирование',
    this.footer,
    this.cooldown = const Duration(seconds: 3),
    this.cameraEnabled = false,
  });

  final Future<void> Function(String payload) onScan;
  final String title;
  final Widget? footer;
  final Duration cooldown;

  /// По умолчанию камера выключена (физический сканер в салоне).
  final bool cameraEnabled;

  static Future<void> show(
    BuildContext context, {
    required String title,
    required Future<void> Function(String payload) onScan,
    Widget? footer,
    bool cameraEnabled = false,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.cardBackground,
      builder: (ctx) => UniversalQrScannerSheet(
        title: title,
        onScan: onScan,
        footer: footer,
        cameraEnabled: cameraEnabled,
      ),
    );
  }

  @override
  State<UniversalQrScannerSheet> createState() =>
      _UniversalQrScannerSheetState();
}

class _UniversalQrScannerSheetState extends State<UniversalQrScannerSheet> {
  MobileScannerController? _camera;
  final FocusNode _hidFocus = FocusNode();
  final TextEditingController _manualController = TextEditingController();
  String _hidBuffer = '';
  String? _lastPayload;
  DateTime? _lastAt;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (widget.cameraEnabled) {
      _camera = MobileScannerController(
        detectionSpeed: DetectionSpeed.normal,
        facing: CameraFacing.back,
      );
    }
    _hidFocus.addListener(_onHidFocusChange);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _requestHidFocus();
    });
  }

  @override
  void dispose() {
    _hidFocus.removeListener(_onHidFocusChange);
    _camera?.dispose();
    _hidFocus.dispose();
    _manualController.dispose();
    super.dispose();
  }

  void _onHidFocusChange() {
    if (mounted) setState(() {});
  }

  void _requestHidFocus() => _hidFocus.requestFocus();

  bool get _hidFocused => _hidFocus.hasFocus;

  bool _shouldSkip(String payload) {
    final now = DateTime.now();
    if (_lastPayload == payload &&
        _lastAt != null &&
        now.difference(_lastAt!) < widget.cooldown) {
      return true;
    }
    _lastPayload = payload;
    _lastAt = now;
    return false;
  }

  String _normalizeIncoming(String payload) =>
      HidRussianKeyboardLayout.normalizePayload(payload.trim());

  Future<void> _dispatch(String payload) async {
    final text = _normalizeIncoming(payload);
    if (text.isEmpty || _busy) return;
    if (_shouldSkip(text)) return;
    setState(() => _busy = true);
    unawaited(SystemSound.play(SystemSoundType.click));
    unawaited(HapticFeedback.mediumImpact());
    try {
      await widget.onScan(text);
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        _requestHidFocus();
      }
    }
  }

  void _onDetect(BarcodeCapture capture) {
    final barcodes = capture.barcodes;
    if (barcodes.isEmpty) return;
    final raw = barcodes.first.rawValue;
    if (raw == null || raw.trim().isEmpty) return;
    unawaited(_dispatch(raw));
  }

  KeyEventResult _onHidKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final label = event.logicalKey.keyLabel;
    if (event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.numpadEnter) {
      final line = _hidBuffer.trim();
      _hidBuffer = '';
      if (line.isNotEmpty) {
        unawaited(_dispatch(line));
      }
      return KeyEventResult.handled;
    }
    if (label.length == 1 &&
        label != 'Shift' &&
        label != 'Shift Left' &&
        label != 'Shift Right') {
      final normalized = HidRussianKeyboardLayout.normalizeChar(label);
      _hidBuffer += normalized;
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _submitManual() {
    final text = _manualController.text.trim();
    if (text.isEmpty) return;
    _manualController.clear();
    unawaited(_dispatch(text));
    _requestHidFocus();
  }

  Widget _buildScannerStatusBadge() {
    final ready = _hidFocused && !_busy;
    final bg = ready ? const Color(0xFF1B5E20) : const Color(0xFFF9A825);
    final fg = ready ? Colors.white : Colors.black87;
  final label = ready
        ? 'Физический сканер готов — наведите на QR-код бирки'
        : _busy
            ? 'Обработка скана…'
            : 'Нажмите для активации сканера';

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: _requestHidFocus,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Row(
            children: [
              Icon(
                ready ? Icons.usb_outlined : Icons.touch_app_outlined,
                color: fg,
                size: 26,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: AppTypography.productMeta().copyWith(
                    color: fg,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    height: 1.25,
                  ),
                ),
              ),
              if (_busy)
                SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: fg,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final viewHeight = MediaQuery.sizeOf(context).height;
    final cameraHeight = (viewHeight * 0.42).clamp(220.0, 420.0);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _requestHidFocus,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    widget.title,
                    style: AppTypography.heading(fontSize: 18),
                  ),
                ),
                IconButton(
                  tooltip: 'Закрыть',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: _buildScannerStatusBadge(),
          ),
          if (widget.cameraEnabled) ...[
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'Камера активна; повтор того же QR — не чаще '
                '${widget.cooldown.inSeconds} с.',
                style: AppTypography.productMeta(),
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  height: cameraHeight,
                  child: ColoredBox(
                    color: Colors.black,
                    child: MobileScanner(
                      controller: _camera!,
                      onDetect: _onDetect,
                    ),
                  ),
                ),
              ),
            ),
          ] else ...[
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'Повтор того же кода — не чаще ${widget.cooldown.inSeconds} с. '
                'USB/BT-сканер пикает в активный режим выше.',
                style: AppTypography.productMeta(),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Focus(
              focusNode: _hidFocus,
              onKeyEvent: _onHidKey,
              child: const SizedBox(width: 1, height: 1),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _manualController,
                    textInputAction: TextInputAction.done,
                    decoration: const InputDecoration(
                      isDense: true,
                      hintText: 'Ручной ввод или вставка кода',
                      prefixIcon: Icon(Icons.keyboard_outlined, size: 20),
                    ),
                    onSubmitted: (_) => _submitManual(),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _busy ? null : _submitManual,
                  child: const Text('OK'),
                ),
              ],
            ),
          ),
          if (widget.footer != null) ...[
            const Divider(height: 16),
            widget.footer!,
          ],
          SizedBox(height: MediaQuery.paddingOf(context).bottom + 8),
        ],
      ),
    );
  }
}