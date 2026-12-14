import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/l10n/support_localizations.dart';
import '../../../../core/services/customer_support_contact_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';

class CustomerSupportContactButton extends StatelessWidget {
  const CustomerSupportContactButton({
    super.key,
    this.compact = false,
  });

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final lang = context.langCode;
    final label = supportTr(SupportStringKeys.contactSellerSupport, lang);

    if (compact) {
      return TextButton.icon(
        onPressed: () => _openSupport(context),
        icon: const Icon(Icons.support_agent_outlined, size: 20),
        label: Text(label),
      );
    }

    return SizedBox(
      width: double.infinity,
      height: 48,
      child: OutlinedButton.icon(
        onPressed: () => _openSupport(context),
        icon: const Icon(Icons.support_agent_outlined, size: 20),
        label: Text(label),
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.textPrimary,
          side: const BorderSide(color: AppColors.border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: AppTypography.caption(fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  Future<void> _openSupport(BuildContext context) async {
    final lang = context.langCode;
    final contact = await CustomerSupportContactService().loadForCurrentUser();
    if (!context.mounted) return;

    final primary = contact.primaryDialable ?? contact.phone ?? '';
    if (primary.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(supportTr(SupportStringKeys.contactUnavailable, lang)),
        ),
      );
      return;
    }

    final telUri = _telUri(primary);
    if (telUri != null) {
      final launched = await launchUrl(telUri);
      if (launched) return;
    }

    await Clipboard.setData(ClipboardData(text: primary));
    if (!context.mounted) return;
    final who = contact.isAdminFallback
        ? supportTr(SupportStringKeys.contactAdminFallback, lang)
        : (contact.sellerName?.trim().isNotEmpty == true
            ? contact.sellerName!.trim()
            : supportTr(SupportStringKeys.contactSellerFallback, lang));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          supportTrFormat(
            SupportStringKeys.contactCopied,
            lang,
            {'name': who, 'contact': primary},
          ),
        ),
      ),
    );
  }

  Uri? _telUri(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final first = trimmed.split(RegExp(r'[/|,]')).first.trim();
    final digits = first.replaceAll(RegExp(r'[^\d+]'), '');
    if (digits.length < 8) return null;
    return Uri(scheme: 'tel', path: digits);
  }
}