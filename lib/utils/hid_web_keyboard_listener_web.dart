import 'dart:async';
import 'dart:html' as html;

import 'hid_russian_keyboard_layout.dart';
import 'hid_scanner_burst_buffer.dart';

/// Глобальный перехват USB-HID в capture-фазе окна (Chrome PWA).
class HidWebKeyboardListener {
  HidWebKeyboardListener({
    required void Function(String raw) onScan,
    bool Function()? isManualInputActive,
  })  : _onScan = onScan,
        _isManualInputActive = isManualInputActive;

  final void Function(String raw) _onScan;
  final bool Function()? _isManualInputActive;

  late final HidScannerBurstBuffer _buffer = HidScannerBurstBuffer(
    onCommit: (raw) {
      final normalized = HidRussianKeyboardLayout.normalizePayload(raw);
      if (normalized.isNotEmpty) {
        _onScan(normalized);
      }
    },
  );

  void Function(html.Event)? _listener;

  void start() {
    if (_listener != null) return;
    _listener = _onKeyDown;
    html.window.addEventListener('keydown', _listener!, capture: true);
  }

  void stop() {
    final listener = _listener;
    if (listener != null) {
      html.window.removeEventListener('keydown', listener, capture: true);
      _listener = null;
    }
    _buffer.dispose();
  }

  void _onKeyDown(html.Event event) {
    if (_isManualInputActive?.call() == true) {
      return;
    }

    final keyboard = event as html.KeyboardEvent;
    final key = keyboard.key ?? '';

    final handled = _buffer.handleKeyDown(
      key,
      altKey: keyboard.altKey,
      ctrlKey: keyboard.ctrlKey,
      metaKey: keyboard.metaKey,
    );

    if (handled) {
      event.preventDefault();
      event.stopPropagation();
    }
  }
}