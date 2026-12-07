import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';
import '../utils/hid_russian_keyboard_layout.dart';
import '../utils/hid_web_keyboard_listener.dart';

/// Потоковый QR-сканер: опционально камера + HID-клавиатура (USB/BT 2D).
class UniversalQrScannerSheet extends StatefulWidget {
  const UniversalQrScannerSheet({
    super.key,
    required this.onScan,
    this.title = 'Сканирование',
    this.footer,
    this.cooldown = const Duration(seconds: 3),
    this.cameraEnabled = false,
    this.scanFeedback,
  });

  final Future<void> Function(String payload) onScan;
  final String title;
  final Widget? footer;
  final Duration cooldown;
  final Widget? scanFeedback;

  /// По умолчанию камера выключена (физический сканер в салоне).
  final bool cameraEnabled;

  static Future<void> show(
    BuildContext context, {
    required String title,
    required Future<void> Function(String payload) onScan,
    Widget? footer,
    bool cameraEnabled = false,
    Widget? scanFeedback,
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
        scanFeedback: scanFeedback,
      ),
    );
  }

  @override
  State<UniversalQrScannerSheet> createState() =>
      _UniversalQrScannerSheetState();
}

class _UniversalQrScannerSheetState extends State<UniversalQrScannerSheet> {
  static const _debounceMs = 135;
  static const _burstGapMs = 200;
  static const _maxBurstMs = 500;
  static const _minAutoLen = 4;

  MobileScannerController? _camera;
  final FocusNode _hidFocus = FocusNode();
  final TextEditingController _hidController = TextEditingController();
  late final HidWebKeyboardListener _hidKeyboardListener;
  Timer? _hidDebounce;
  DateTime? _burstStart;
  DateTime? _lastCharAt;

  String? _lastPayload;
  DateTime? _lastAt;
  bool _busy = false;
  String? _lastRawScanDisplay;

  @override
  void initState() {
    super.initState();
    if (widget.cameraEnabled) {
      _camera = MobileScannerController(
        detectionSpeed: DetectionSpeed.normal,
        facing: CameraFacing.back,
      );
    }
    _hidKeyboardListener = HidWebKeyboardListener(
      onScan: (raw) => unawaited(_dispatch(raw)),
      isManualInputActive: () => _hidFocus.hasFocus,
    );
    _hidKeyboardListener.start();
    _hidFocus.addListener(_onHidFocusChange);
    if (!kIsWeb) {
      _hidController.addListener(_onHidControllerChanged);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _requestHidFocus();
      });
    }
  }

  @override
  void dispose() {
    _hidDebounce?.cancel();
    _hidKeyboardListener.stop();
    if (!kIsWeb) {
      _hidController.removeListener(_onHidControllerChanged);
    }
    _hidFocus.removeListener(_onHidFocusChange);
    _camera?.dispose();
    _hidFocus.dispose();
    _hidController.dispose();
    super.dispose();
  }

  void _onHidFocusChange() {
    if (mounted) setState(() {});
  }

  void _requestHidFocus() {
    if (!mounted) return;
    FocusScope.of(context).requestFocus(_hidFocus);
  }

  bool get _hidFocused => _hidFocus.hasFocus;

  void _onHidControllerChanged() {
    if (kIsWeb) return;
    final now = DateTime.now();
    if (_burstStart == null ||
        _lastCharAt == null ||
        now.difference(_lastCharAt!) >
            const Duration(milliseconds: _burstGapMs)) {
      _burstStart = now;
    }
    _lastCharAt = now;

    _hidDebounce?.cancel();
    _hidDebounce = Timer(const Duration(milliseconds: _debounceMs), () {
      if (!mounted || _busy) return;
      final text = _hidController.text.trim();
      if (text.length < _minAutoLen ||
          _burstStart == null ||
          _lastCharAt == null) {
        return;
      }
      final burstMs = _lastCharAt!.difference(_burstStart!).inMilliseconds;
      if (burstMs <= _maxBurstMs) {
        _submitManualField();
      }
    });
  }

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
    final raw = payload.trim();
    if (raw.isEmpty || _busy) return;

    if (mounted) {
      setState(() => _lastRawScanDisplay = raw);
    }

    final text = _normalizeIncoming(raw);
    if (text.isEmpty) return;
    if (_shouldSkip(text)) return;

    setState(() => _busy = true);
    unawaited(SystemSound.play(SystemSoundType.click));
    unawaited(HapticFeedback.mediumImpact());
    try {
      await widget.onScan(text);
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        if (!kIsWeb) {
          _requestHidFocus();
        }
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

  void _submitManualField() {
    final raw = _hidController.text.trim();
    if (raw.isEmpty || _busy) return;
    _hidController.clear();
    _hidDebounce?.cancel();
    _burstStart = null;
    _lastCharAt = null;
    unawaited(_dispatch(raw));
  }

  Widget _buildScannerStatusBadge() {
    final bool ready;
    final String label;
    if (kIsWeb) {
      ready = !_busy;
      label = ready
          ? '🟢 USB/BT сканер активен — можно сканировать бирку'
          : 'Обработка скана…';
    } else {
      ready = _hidFocused && !_busy;
      label = ready
          ? 'Физический сканер готов — наведите на QR-код бирки'
          : _busy
              ? 'Обработка скана…'
              : 'Нажмите для активации сканера';
    }

    final bg = ready ? const Color(0xFF1B5E20) : const Color(0xFFF9A825);
    final fg = ready ? Colors.white : Colors.black87;

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: kIsWeb ? null : _requestHidFocus,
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

  Widget _buildLastScanLine() {
    final last = _lastRawScanDisplay;
    if (last == null || last.isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: SelectableText(
        'Последний скан: $last',
        style: AppTypography.productMeta().copyWith(
          fontWeight: FontWeight.w600,
          fontSize: 15,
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
      onTap: kIsWeb ? null : _requestHidFocus,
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
          _buildLastScanLine(),
          if (widget.scanFeedback != null) widget.scanFeedback!,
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
                kIsWeb
                    ? 'Повтор того же кода — не чаще ${widget.cooldown.inSeconds} с. '
                        'Сканер работает глобально, поле ниже — только для ручного ввода.'
                    : 'Повтор того же кода — не чаще ${widget.cooldown.inSeconds} с. '
                        'USB/BT-сканер пикает в активный режим выше.',
                style: AppTypography.productMeta(),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    controller: _hidController,
                    focusNode: _hidFocus,
                    autofocus: !kIsWeb,
                    enableSuggestions: false,
                    autocorrect: false,
                    textInputAction: TextInputAction.done,
                    onTap: _requestHidFocus,
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: kIsWeb
                          ? 'Ручной ввод кода (Enter / OK)'
                          : 'Сканер / ручной ввод кода',
                      prefixIcon: const Icon(Icons.keyboard_outlined, size: 20),
                      helperText: kIsWeb
                          ? 'При фокусе в поле USB-сканер не дублируется сюда'
                          : 'Быстрый пик сканера — авто; медленный ввод — Enter или OK',
                      helperMaxLines: 2,
                    ),
                    onSubmitted: (_) => _submitManualField(),
                  ),
                ),
                const SizedBox(width: 8),
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: FilledButton(
                    onPressed: _busy ? null : _submitManualField,
                    child: const Text('OK'),
                  ),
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