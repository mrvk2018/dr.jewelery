import 'package:flutter_test/flutter_test.dart';
import 'package:jewelry_sunlight_store/utils/hid_scanner_burst_buffer.dart';

void main() {
  test('Enter commits buffered scanner string', () {
    final commits = <String>[];
    final buffer = HidScannerBurstBuffer(onCommit: commits.add);

    buffer.handleKeyDown('1', altKey: false, ctrlKey: false, metaKey: false);
    buffer.handleKeyDown('9', altKey: false, ctrlKey: false, metaKey: false);
    buffer.handleKeyDown('1', altKey: false, ctrlKey: false, metaKey: false);
    buffer.handleKeyDown('0', altKey: false, ctrlKey: false, metaKey: false);
    buffer.handleKeyDown('1', altKey: false, ctrlKey: false, metaKey: false);

    expect(
      buffer.handleKeyDown('Enter', altKey: false, ctrlKey: false, metaKey: false),
      isTrue,
    );
    expect(commits, ['19101']);
    expect(buffer.isEmpty, isTrue);
  });

  test('debounce auto-commits fast burst of at least 4 chars', () async {
    final commits = <String>[];
    final buffer = HidScannerBurstBuffer(
      onCommit: commits.add,
      debounceMs: 50,
    );

    for (final c in ['a', 'b', 'c', 'd']) {
      buffer.handleKeyDown(c, altKey: false, ctrlKey: false, metaKey: false);
    }

    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(commits, ['abcd']);
  });

  test('ignores modifier-only keys', () {
    final commits = <String>[];
    final buffer = HidScannerBurstBuffer(onCommit: commits.add);

    expect(
      buffer.handleKeyDown('a', altKey: true, ctrlKey: false, metaKey: false),
      isFalse,
    );
    expect(commits, isEmpty);
  });

  test('maps cyrillic through normalizeChar in buffer', () {
    final commits = <String>[];
    final buffer = HidScannerBurstBuffer(onCommit: commits.add);

    buffer.handleKeyDown('ф', altKey: false, ctrlKey: false, metaKey: false);
    buffer.handleKeyDown('Enter', altKey: false, ctrlKey: false, metaKey: false);

    expect(commits, ['a']);
  });
}