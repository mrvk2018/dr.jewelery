import 'dart:async';
import 'dart:convert';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import '../../../../core/constants/toss_payments_config.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/l10n/payment_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import 'toss_payment_redirect.dart';
import 'toss_payment_web_host_stub.dart'
    if (dart.library.html) 'toss_payment_web_host_web.dart';
import 'toss_payment_web_view_types.dart';
import 'toss_payment_widget_html.dart';
import '../widgets/toss_payment_cheat_sheet.dart';

export 'toss_payment_web_view_types.dart';

/// Toss Payments v2: WebView на Android/iOS, DOM host на Web PWA.
class TossWebViewPage extends StatelessWidget {
  const TossWebViewPage({
    super.key,
    required this.clientKey,
    required this.orderId,
    required this.amount,
    required this.successUrl,
    required this.failUrl,
    required this.orderName,
    this.customerName = '',
    this.customerEmail = '',
  });

  final String clientKey;
  final String orderId;
  final int amount;
  final String successUrl;
  final String failUrl;
  final String orderName;
  final String customerName;
  final String customerEmail;

  @override
  Widget build(BuildContext context) {
    if (kIsWeb) {
      return buildTossPaymentWebHost(
        clientKey: clientKey,
        orderId: orderId,
        amount: amount,
        successUrl: successUrl,
        failUrl: failUrl,
        orderName: orderName,
        customerName: customerName,
        customerEmail: customerEmail,
      );
    }

    return _TossWebViewMobilePage(
      clientKey: clientKey,
      orderId: orderId,
      amount: amount,
      successUrl: successUrl,
      failUrl: failUrl,
      orderName: orderName,
      customerName: customerName,
      customerEmail: customerEmail,
    );
  }
}

class _TossWebViewMobilePage extends StatefulWidget {
  const _TossWebViewMobilePage({
    required this.clientKey,
    required this.orderId,
    required this.amount,
    required this.successUrl,
    required this.failUrl,
    required this.orderName,
  this.customerName = '',
    this.customerEmail = '',
  });

  final String clientKey;
  final String orderId;
  final int amount;
  final String successUrl;
  final String failUrl;
  final String orderName;
  final String customerName;
  final String customerEmail;

  @override
  State<_TossWebViewMobilePage> createState() => _TossWebViewMobilePageState();
}

class _TossWebViewMobilePageState extends State<_TossWebViewMobilePage> {
  late final WebViewController _controller;
  final AppLinks _appLinks = AppLinks();
  StreamSubscription<Uri>? _deepLinkSubscription;
  var _isLoading = true;
  var _isCompleting = false;
  var _tossWidgetsReady = false;

  @override
  void initState() {
    super.initState();
    unawaited(_subscribePaymentDeepLinks());
    final html = TossPaymentWidgetHtml.build(
      clientKey: widget.clientKey,
      customerKey: widget.orderId,
      orderId: widget.orderId,
      amount: widget.amount,
      successUrl: widget.successUrl,
      failUrl: widget.failUrl,
      orderName: widget.orderName,
      customerName: widget.customerName,
      customerEmail: widget.customerEmail,
      includeNativeCardAppScheme: true,
    );

    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setOnConsoleMessage((JavaScriptConsoleMessage message) {
        debugPrint('🛑 TOSS JS CONSOLE: ${message.message}');
      })
      ..addJavaScriptChannel(
        'TossBridge',
        onMessageReceived: (message) => _onTossBridgeMessage(message.message),
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) {
            if (mounted) setState(() => _isLoading = true);
          },
          onPageFinished: (_) {
            if (mounted) setState(() => _isLoading = false);
          },
          onNavigationRequest: _onNavigationRequest,
          onUrlChange: (change) {
            final url = change.url;
            if (url == null) return;
            if (_handleRedirectUrl(url)) return;
            if (!TossPaymentRedirect.isHttpOrHttpsUrl(url)) {
              unawaited(_launchExternalUrl(url));
            }
          },
          onWebResourceError: (error) {
            debugPrint(
              '[TossWebView] onWebResourceError '
              'code=${error.errorCode} '
              'type=${error.errorType} '
              'description=${error.description} '
              'url=${error.url}',
            );
            if (_isCriticalWebResourceError(error)) {
              _handleCriticalWebViewFailure(
                'webResourceError: ${error.description}',
              );
            }
          },
          onHttpError: (error) {
            debugPrint(
              '[TossWebView] onHttpError '
              'statusCode=${error.response?.statusCode} '
              'url=${error.request?.uri}',
            );
            if (_isCriticalHttpError(error)) {
              _handleCriticalWebViewFailure(
                'httpError: status=${error.response?.statusCode}',
              );
            }
          },
        ),
      )
      ..loadHtmlString(
        html,
        baseUrl: TossPaymentWidgetHtml.mobileDocumentBaseUrl,
      );

    unawaited(_configurePlatformWebView(_controller));
  }

  Future<void> _subscribePaymentDeepLinks() async {
    if (kIsWeb) return;
    try {
      _deepLinkSubscription = _appLinks.uriLinkStream.listen((uri) {
        final url = uri.toString();
        if (!_shouldAcceptPaymentRedirect(url)) return;
        _handleRedirectUrl(url);
      });
    } catch (error, stackTrace) {
      debugPrint('[TossWebView] app_links subscribe failed: $error');
      debugPrint('$stackTrace');
    }
  }

  bool _shouldAcceptPaymentRedirect(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null) return true;
    final orderIdParam = uri.queryParameters['orderId']?.trim();
    if (orderIdParam == null || orderIdParam.isEmpty) return true;
    return orderIdParam == widget.orderId;
  }

  void _onTossBridgeMessage(String text) {
    if (!mounted) return;
    if (text == 'ready') {
      setState(() => _tossWidgetsReady = true);
      return;
    }

    Map<String, dynamic>? data;
    try {
      final decoded = jsonDecode(text);
      if (decoded is Map<String, dynamic>) {
        data = decoded;
      } else if (decoded is Map) {
        data = Map<String, dynamic>.from(decoded);
      }
    } catch (_) {
      return;
    }

    final type = data?['type']?.toString();
    if (type == 'ready') {
      setState(() => _tossWidgetsReady = true);
      return;
    }
    if (type == 'request-error' || type == 'error') {
      final code = data!['code']?.toString().trim();
      final message = data['message']?.toString().trim();
      _complete(
        TossPaymentWebViewPopResult(
          result: TossPaymentWebViewResult.failed,
          errorCode: code != null && code.isNotEmpty ? code : null,
          errorMessage: message != null && message.isNotEmpty ? message : null,
        ),
      );
    }
  }

  @override
  void dispose() {
    _deepLinkSubscription?.cancel();
    super.dispose();
  }

  Future<void> _configurePlatformWebView(WebViewController controller) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    final platform = controller.platform;
    if (platform is! AndroidWebViewController) return;

    await platform.setMixedContentMode(MixedContentMode.alwaysAllow);
    debugPrint(
      '[TossWebView] Android WebView: DOM Storage enabled by plugin default',
    );
  }

  Future<void> _submitPayment() async {
    if (!_tossWidgetsReady) {
      debugPrint('[TossWebView] Pay tapped before widgets ready');
      return;
    }
    await _controller.runJavaScript('requestTossPayment()');
  }

  NavigationDecision _onNavigationRequest(NavigationRequest request) {
    final url = request.url;
    if (_handleRedirectUrl(url)) {
      return NavigationDecision.prevent;
    }
    if (!TossPaymentRedirect.isHttpOrHttpsUrl(url)) {
      unawaited(_launchExternalUrl(url));
      return NavigationDecision.prevent;
    }
    return NavigationDecision.navigate;
  }

  static String? _convertIntentUrlToAppScheme(String intentUrl) {
    final normalized = intentUrl.trim();
    if (!normalized.toLowerCase().startsWith('intent:')) {
      return null;
    }

    final schemeMatch = RegExp(
      r';scheme=([^;]+);?',
      caseSensitive: false,
    ).firstMatch(normalized);
    final scheme = schemeMatch?.group(1);
    if (scheme == null || scheme.isEmpty) {
      return null;
    }

    final schemeStart = normalized.indexOf('://');
    final intentHash = normalized.indexOf('#Intent');
    if (schemeStart == -1 || intentHash == -1 || intentHash <= schemeStart + 3) {
      return null;
    }

    final path = normalized.substring(schemeStart + 3, intentHash);
    return '$scheme://$path';
  }

  static String? _extractIntentBrowserFallbackUrl(String intentUrl) {
    final match = RegExp(
      r';S\.browser_fallback_url=([^;]+);?',
      caseSensitive: false,
    ).firstMatch(intentUrl);
    if (match == null) {
      return null;
    }
    return Uri.decodeComponent(match.group(1)!);
  }

  Future<void> _launchExternalUrl(String url) async {
    try {
      final candidates = <String>[url];

      if (url.toLowerCase().startsWith('intent:')) {
        final appScheme = _convertIntentUrlToAppScheme(url);
        if (appScheme != null) {
          candidates.insert(0, appScheme);
        }
        final fallback = _extractIntentBrowserFallbackUrl(url);
        if (fallback != null) {
          candidates.add(fallback);
        }
      }

      for (final candidate in candidates) {
        final uri = Uri.tryParse(candidate);
        if (uri == null) {
          continue;
        }
        final launched = await launchUrl(
          uri,
          mode: LaunchMode.externalApplication,
        );
        if (launched) {
          debugPrint('[TossWebView] opened external url: $candidate');
          return;
        }
      }

      debugPrint('[TossWebView] launchUrl failed for all candidates: $candidates');
    } catch (error, stackTrace) {
      debugPrint(
        '[TossWebView] external launch error: $error\n$stackTrace',
      );
    }
  }

  bool _isCriticalWebResourceError(WebResourceError error) {
    if (error.isForMainFrame == true) {
      return true;
    }
    switch (error.errorType) {
      case WebResourceErrorType.connect:
      case WebResourceErrorType.hostLookup:
      case WebResourceErrorType.timeout:
      case WebResourceErrorType.failedSslHandshake:
      case WebResourceErrorType.badUrl:
      case WebResourceErrorType.unsupportedScheme:
      case WebResourceErrorType.redirectLoop:
      case WebResourceErrorType.webContentProcessTerminated:
      case WebResourceErrorType.webViewInvalidated:
        return true;
      default:
        return false;
    }
  }

  bool _isCriticalHttpError(HttpResponseError error) {
    final status = error.response?.statusCode;
    if (status == null || status < 400) {
      return false;
    }
    final uri = error.response?.uri ?? error.request?.uri;
    if (uri == null) {
      return true;
    }
    final host = uri.host.toLowerCase();
    if (host == 'localhost' || host.contains('tosspayments.com')) {
      return true;
    }
    return status >= 500;
  }

  void _handleCriticalWebViewFailure(String reason) {
    debugPrint('[TossWebView] critical failure: $reason');
    if (_isCompleting || !mounted) {
      return;
    }
    setState(() => _isLoading = false);
    _complete(
      TossPaymentWebViewPopResult(
        result: TossPaymentWebViewResult.failed,
        errorMessage: reason,
      ),
    );
  }

  bool _handleRedirectUrl(String url) {
    if (_isCompleting) return true;
    if (!_shouldAcceptPaymentRedirect(url)) return false;

    var popResult = TossPaymentRedirect.resultFromRedirectUrl(
      url: url,
      successUrl: widget.successUrl,
      failUrl: widget.failUrl,
    );
    popResult ??= TossPaymentRedirect.resultFromRedirectUrl(
      url: url,
      successUrl: TossPaymentsConfig.nativeAppSchemeSuccessUrl,
      failUrl: TossPaymentsConfig.nativeAppSchemeFailUrl,
    );
    if (popResult == null) {
      return false;
    }
    _complete(popResult);
    return true;
  }

  void _complete(TossPaymentWebViewPopResult result) {
    if (_isCompleting || !mounted) return;
    _isCompleting = true;
    Navigator.of(context).pop(result);
  }

  void _onUserClose() {
    _complete(
      const TossPaymentWebViewPopResult(
        result: TossPaymentWebViewResult.cancelled,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onUserClose();
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: Text(
            'Toss Payments',
            style: AppTypography.heading(fontSize: 18),
          ),
          leading: IconButton(
            icon: const Icon(Icons.close),
            onPressed: _onUserClose,
          ),
        ),
        body: Column(
          children: [
            const TossPaymentCheatSheetTopBar(),
            Expanded(
              child: Stack(
                children: [
                  WebViewWidget(controller: _controller),
                  if (_isLoading)
                    const Center(
                      child: CircularProgressIndicator(color: AppColors.accent),
                    ),
                ],
              ),
            ),
            SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TossPaymentPayArrowHint(visible: _tossWidgetsReady),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        onPressed:
                            _tossWidgetsReady ? _submitPayment : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.accent,
                          foregroundColor: AppColors.textOnAccent,
                          disabledBackgroundColor:
                              AppColors.accent.withValues(alpha: 0.35),
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          _tossWidgetsReady
                              ? paymentTr(
                                  PaymentStringKeys.tossPayButton,
                                  context.langCode,
                                )
                              : paymentTr(
                                  PaymentStringKeys.tossLoadingWidgets,
                                  context.langCode,
                                ),
                          style: AppTypography.caption(
                            fontWeight: FontWeight.w700,
                            color: AppColors.textOnAccent,
                          ).copyWith(fontSize: 15),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}