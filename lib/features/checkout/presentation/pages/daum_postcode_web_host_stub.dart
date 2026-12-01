import 'package:flutter/material.dart';

import '../../../../core/services/korean_address_service.dart';

Widget buildDaumPostcodeWebHost({
  required String initialQuery,
  ValueChanged<KoreanAddressLookupResult?>? onResult,
}) {
  throw UnsupportedError('Daum Postcode Web host is only available on Web');
}