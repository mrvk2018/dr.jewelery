import 'dart:async';

import 'hid_russian_keyboard_layout.dart';

/// Сборка символов HID-сканера: Enter или debounce после быстрого пакета.
class HidScannerBurstBuffer {
  HidScannerBurstBuffer({
    required this.onCommit,
    this.debounceMs = 135,
    this.burstGapMs = 200,
    this.maxBurstMs = 500,
    this.minAutoLen = 4,
  });

  final void Function(String raw) onCommit;
  final int debounceMs;
  final int burstGapMs;
  final int maxBurstMs;
  final int minAutoLen;

  final StringBuffer _buffer = StringBuffer();
  DateTime? _burstStart;
  DateTime? _lastCharAt;
  Timer? _debounce;

  String get text => _buffer.toString();

  bool get isEmpty => _buffer.isEmpty;

  /// `true` — событие обработано как часть скана (можно preventDefault на Web).
  bool handleKeyDown(String key, {required bool altKey, required bool ctrlKey, required bool metaKey}) {
    if (ctrlKey || altKey || metaKey) {
      return false;
    }

    if (key == 'Enter' || key == 'NumpadEnter') {
      return _commitBuffer();
    }

    if (key == 'Shift' || key == 'Control' || key == 'Alt' || key == 'Meta') {
      return false;
    }

    if (key.length != 1) {
      return false;
    }

    final normalized = HidRussianKeyboardLayout.normalizeChar(key);
    _appendChar(normalized);
    _armDebounce();
    return true;
  }

  bool _appendChar(String char) {
    final now = DateTime.now();
    if (_burstStart == null ||
        _lastCharAt == null ||
        now.difference(_lastCharAt!) > Duration(milliseconds: burstGapMs)) {
      _burstStart = now;
      _buffer.clear();
    }
    _lastCharAt = now;
    _buffer.write(char);
    return true;
  }

  void _armDebounce() {
    _debounce?.cancel();
    _debounce = Timer(Duration(milliseconds: debounceMs), _onDebounce);
  }

  void _onDebounce() {
    final raw = _buffer.toString().trim();
    if (raw.length < minAutoLen || _burstStart == null || _lastCharAt == null) {
      return;
    }
    final burstMs = _lastCharAt!.difference(_burstStart!).inMilliseconds;
    if (burstMs <= maxBurstMs) {
      _commitBuffer();
    }
  }

  bool _commitBuffer() {
    final raw = _buffer.toString().trim();
    _clear();
    if (raw.isEmpty) {
      return false;
    }
    onCommit(raw);
    return true;
  }

  void _clear() {
    _debounce?.cancel();
    _debounce = null;
    _buffer.clear();
    _burstStart = null;
    _lastCharAt = null;
  }

  void dispose() {
    _debounce?.cancel();
  }
}