import 'package:flutter_test/flutter_test.dart';
import 'package:jewelry_sunlight_store/utils/hid_russian_keyboard_layout.dart';

void main() {
  test('maps ЙЦУКЕН letters to QWERTY (lowercase)', () {
    expect(
      HidRussianKeyboardLayout.normalizePayload('йцукен'),
      'qwerty',
    );
    expect(
      HidRussianKeyboardLayout.normalizePayload('фва'),
      'adf',
    );
  });

  test('maps scanned UUID-like string from Russian layout', () {
    const mangled = 'ф12345678-1234-1234-1234-123456789012';
    expect(
      HidRussianKeyboardLayout.normalizePayload(mangled),
      'a12345678-1234-1234-1234-123456789012',
    );
  });

  test('leaves ASCII SKU and digits unchanged', () {
    const sku = '6162-ABC_99';
    expect(HidRussianKeyboardLayout.normalizePayload(sku), sku);
  });

  test('normalizes mixed Cyrillic SKU fragment', () {
    expect(
      HidRussianKeyboardLayout.normalizePayload('6162-фис'),
      '6162-abc',
    );
  });
}