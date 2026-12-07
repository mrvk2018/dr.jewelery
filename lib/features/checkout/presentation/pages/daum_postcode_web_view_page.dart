import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/l10n/checkout_localizations.dart';
import '../../../../core/services/korean_address_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import 'daum_postcode_embed.dart';

/// Android / iOS: Daum Postcode во встроенном WebView.
class DaumPostcodeWebViewPage extends StatefulWidget {
  const DaumPostcodeWebViewPage({
    super.key,
    this.initialQuery = '',
  });

  /// Предзаполнение поиска (индекс 21812 или фрагмент адреса).
  final String initialQuery;

  @override
  State<DaumPostcodeWebViewPage> createState() =>
      _DaumPostcodeWebViewPageState();
}

class _DaumPostcodeWebViewPageState extends State<DaumPostcodeWebViewPage> {
  late final WebViewController _controller;
  var _isLoading = true;
  var _isCompleting = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    final html = DaumPostcodeEmbed.buildMobileWebViewHtml(
      initialQuery: widget.initialQuery,
    );

    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel(
        'DaumBridge',
        onMessageReceived: _onDaumBridgeMessage,
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) {
            if (mounted) {
              setState(() {
                _isLoading = true;
                _loadError = null;
              });
            }
          },
          onPageFinished: (_) {
            if (mounted) setState(() => _isLoading = false);
          },
          onWebResourceError: (error) {
            debugPrint(
              '[DaumPostcode] onWebResourceError '
              'code=${error.errorCode} description=${error.description}',
            );
            if (error.isForMainFrame == true && mounted) {
              final lang = context.langCode;
              setState(
                () => _loadError = checkoutTrFormat(
                  CheckoutStringKeys.daumLoadFailed,
                  lang,
                  {'detail': error.description},
                ),
              );
            }
          },
        ),
      )
      ..loadHtmlString(html, baseUrl: DaumPostcodeEmbed.htmlBaseUrl);

    unawaited(_configurePlatformWebView(_controller));
  }

  Future<void> _configurePlatformWebView(WebViewController controller) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    final platform = controller.platform;
    if (platform is! AndroidWebViewController) return;
    await platform.setMixedContentMode(MixedContentMode.alwaysAllow);
  }

  void _onDaumBridgeMessage(JavaScriptMessage message) {
    if (_isCompleting || !mounted) return;

    try {
      final decoded = jsonDecode(message.message);
      if (decoded is! Map<String, dynamic>) return;

      if (decoded['error'] != null) {
        setState(
          () => _loadError = checkoutTr(
            CheckoutStringKeys.daumServiceUnavailable,
            context.langCode,
          ),
        );
        return;
      }

      if (decoded['cancel'] == true) {
        _pop(null);
        return;
      }

      final postalCode = (decoded['zonecode'] as String?)?.trim() ?? '';
      final roadAddress = (decoded['roadAddress'] as String?)?.trim() ?? '';
      if (postalCode.isEmpty || roadAddress.isEmpty) return;

      _pop(
        KoreanAddressLookupResult(
          postalCode: postalCode,
          roadAddress: roadAddress,
        ),
      );
    } catch (error, stackTrace) {
      debugPrint('[DaumPostcode] bridge parse error: $error');
      debugPrint('$stackTrace');
    }
  }

  void _pop(KoreanAddressLookupResult? result) {
    if (_isCompleting || !mounted) return;
    _isCompleting = true;
    Navigator.of(context).pop(result);
  }

  Widget _buildBody() {
    return Stack(
      children: [
        WebViewWidget(controller: _controller),
        if (_isLoading)
          const Center(
            child: CircularProgressIndicator(color: AppColors.accent),
          ),
        if (_loadError != null)
          Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                _loadError!,
                textAlign: TextAlign.center,
                style: AppTypography.productMeta(),
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _pop(null);
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: Text(
            '주소 검색',
            style: AppTypography.heading(fontSize: 18),
          ),
          leading: IconButton(
            icon: const Icon(Icons.close),
            onPressed: () => _pop(null),
          ),
        ),
        body: _buildBody(),
      ),
    );
  }
}