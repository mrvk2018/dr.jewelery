// Web PWA: Daum Postcode в реальном DOM (webview_flutter в диалоге не рендерит JS).

import 'dart:async';
import 'dart:convert';
import 'dart:html' as html;
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';

import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/l10n/checkout_localizations.dart';
import '../../../../core/services/korean_address_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import 'daum_postcode_embed.dart';

int _daumViewId = 0;

Widget buildDaumPostcodeWebHost({
  required String initialQuery,
  ValueChanged<KoreanAddressLookupResult?>? onResult,
}) {
  return DaumPostcodeWebHost(
    initialQuery: initialQuery,
    onResult: onResult,
  );
}

class DaumPostcodeWebHost extends StatefulWidget {
  const DaumPostcodeWebHost({
    super.key,
    required this.initialQuery,
    this.onResult,
  });

  final String initialQuery;
  final ValueChanged<KoreanAddressLookupResult?>? onResult;

  @override
  State<DaumPostcodeWebHost> createState() => _DaumPostcodeWebHostState();
}

class _DaumPostcodeWebHostState extends State<DaumPostcodeWebHost> {
  late final String _viewType;
  late final String _containerId;
  StreamSubscription<html.Event>? _messageSub;
  var _isReady = false;
  var _isCompleting = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    final id = _daumViewId++;
    _containerId = 'daum-postcode-wrap-$id';
    _viewType = 'daum-postcode-host-$id';
    _registerDomHost();
    _messageSub = html.window.onMessage.listen(_onWindowMessage);
    Future<void>.delayed(const Duration(milliseconds: 900), () {
      if (mounted && !_isCompleting) {
        setState(() => _isReady = true);
      }
    });
  }

  @override
  void dispose() {
    _messageSub?.cancel();
    super.dispose();
  }

  void _registerDomHost() {
    // ignore: undefined_prefixed_name
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int viewId) {
      final root = html.DivElement()
        ..style.width = '100%'
        ..style.height = '100%'
        ..style.overflow = 'hidden'
        ..style.backgroundColor = '#ffffff';

      final wrap = html.DivElement()
        ..id = _containerId
        ..style.width = '100%'
        ..style.height = '100%'
        ..style.minHeight = '360px';
      root.append(wrap);

      final script = html.ScriptElement()
        ..type = 'text/javascript'
        ..text = DaumPostcodeEmbed.buildDomEmbedScript(
          containerId: _containerId,
          initialQuery: widget.initialQuery,
        );
      root.append(script);

      return root;
    });
  }

  void _onWindowMessage(html.MessageEvent event) {
    if (_isCompleting || !mounted) return;

    final envelope = _parseEnvelope(event.data);
    if (envelope == null) return;
    if (envelope['source']?.toString() != 'dr-jewelry-daum') return;

    final payload = envelope['payload'];
    if (payload is! Map) return;
    final map = Map<String, dynamic>.from(payload);

    if (map['error'] != null) {
      setState(() {
        _loadError = checkoutTr(
          CheckoutStringKeys.daumServiceUnavailable,
          context.langCode,
        );
        _isReady = true;
      });
      return;
    }

    if (map['cancel'] == true) {
      _complete(null);
      return;
    }

    final postalCode = (map['zonecode'] as String?)?.trim() ?? '';
    final roadAddress = (map['roadAddress'] as String?)?.trim() ?? '';
    if (postalCode.isEmpty || roadAddress.isEmpty) return;

    if (!_isReady) setState(() => _isReady = true);

    _complete(
      KoreanAddressLookupResult(
        postalCode: postalCode,
        roadAddress: roadAddress,
      ),
    );
  }

  Map<String, dynamic>? _parseEnvelope(Object? data) {
    if (data == null) return null;
    if (data is String) {
      try {
        final decoded = jsonDecode(data);
        if (decoded is Map<String, dynamic>) return decoded;
        if (decoded is Map) return Map<String, dynamic>.from(decoded);
      } catch (_) {}
    }
    if (data is Map) return Map<String, dynamic>.from(data);
    return null;
  }

  void _complete(KoreanAddressLookupResult? result) {
    if (_isCompleting || !mounted) return;
    _isCompleting = true;
    widget.onResult?.call(result);
    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        HtmlElementView(viewType: _viewType),
        if (!_isReady)
          const Center(
            child: CircularProgressIndicator(color: AppColors.accent),
          ),
        if (_loadError != null)
          Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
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
}