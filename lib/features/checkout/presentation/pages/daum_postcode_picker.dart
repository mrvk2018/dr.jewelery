import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../../core/services/korean_address_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import 'daum_postcode_web_host_stub.dart'
    if (dart.library.html) 'daum_postcode_web_host_web.dart';
import 'daum_postcode_web_view_page.dart';

/// Открывает Daum Postcode: полноэкранно (mobile) или DOM-модалка (Web PWA).
Future<KoreanAddressLookupResult?> openDaumPostcodePicker(
  BuildContext context, {
  String initialQuery = '',
}) {
  final query = initialQuery.trim();

  if (kIsWeb) {
    return showDialog<KoreanAddressLookupResult>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        final height = MediaQuery.sizeOf(dialogContext).height * 0.88;
        final width = MediaQuery.sizeOf(dialogContext).width;
        final dialogWidth = width > 520 ? 520.0 : width - 24;
        return Dialog(
          insetPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
          clipBehavior: Clip.antiAlias,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: SizedBox(
            width: dialogWidth,
            height: height,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppBar(
                  title: Text(
                    '주소 검색',
                    style: AppTypography.heading(fontSize: 18),
                  ),
                  leading: IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(dialogContext).pop(),
                  ),
                  backgroundColor: AppColors.background,
                  foregroundColor: AppColors.textPrimary,
                  elevation: 0,
                ),
                Expanded(
                  child: buildDaumPostcodeWebHost(initialQuery: query),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  return Navigator.of(context).push<KoreanAddressLookupResult>(
    MaterialPageRoute(
      builder: (_) => DaumPostcodeWebViewPage(initialQuery: query),
    ),
  );
}