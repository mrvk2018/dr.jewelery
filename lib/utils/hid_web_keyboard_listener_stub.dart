/// Заглушка: глобальный DOM-перехват HID только на Web.
class HidWebKeyboardListener {
  HidWebKeyboardListener({
    required void Function(String raw) onScan,
    bool Function()? isManualInputActive,
  });

  void start() {}

  void stop() {}
}