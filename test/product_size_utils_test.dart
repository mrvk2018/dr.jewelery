import 'package:flutter_test/flutter_test.dart';
import 'package:jewelry_sunlight_store/core/utils/product_size_utils.dart';

void main() {
  group('parseProductSizeInput', () {
    test('single scalar', () {
      final parsed = parseProductSizeInput('17,5');
      expect(parsed.sizeValue, 17.5);
      expect(parsed.availableSizes, [17.5]);
      expect(parsed.sizeText, isNull);
    });

    test('hyphen range', () {
      final parsed = parseProductSizeInput('18-20');
      expect(parsed.sizeValue, 18.0);
      expect(parsed.availableSizes, [18.0, 20.0]);
      expect(parsed.sizeText, '18-20');
    });

    test('slash range', () {
      final parsed = parseProductSizeInput('18/20');
      expect(parsed.sizeText, '18/20');
      expect(parsed.availableSizes, [18.0, 20.0]);
    });

    test('backslash normalizes to slash then range', () {
      final parsed = parseProductSizeInput(r'18\20');
      expect(parsed.sizeText, '18/20');
      expect(parsed.availableSizes, [18.0, 20.0]);
    });

    test('empty clears', () {
      final fields = productSizeDbFieldsFromInput('  ');
      expect(fields['size_value'], isNull);
      expect(fields['size_text'], isNull);
      expect(fields['available_sizes'], isEmpty);
    });
  });

  group('productSizeLabelFromRow', () {
    test('prefers size_text', () {
      expect(
        productSizeLabelFromRow({
          'size_text': '18-20',
          'size_value': 18,
          'available_sizes': [18, 20],
        }),
        '18-20',
      );
    });
  });

  group('productSizeEditInitialText', () {
    test('loads size_text for edit form', () {
      expect(
        productSizeEditInitialText({'size_text': '18/20', 'size_value': 18}),
        '18/20',
      );
    });
  });
}