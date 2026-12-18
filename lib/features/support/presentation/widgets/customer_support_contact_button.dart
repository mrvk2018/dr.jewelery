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

    final phoneDigits = CustomerSupportContactUi.resolvePhoneDigits(contact);
    final displayPhone = CustomerSupportContactUi.displayPhoneLine(contact);
    final messengerUri = CustomerSupportContactUi.resolveMessengerUri(contact);

    if (phoneDigits == null &&
        displayPhone == null &&
        messengerUri == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(supportTr(SupportStringKeys.contactUnavailable, lang)),
        ),
      );
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
          ),
          child: CustomerSupportContactSheet(
            contact: contact,
            phoneDigits: phoneDigits,
            displayPhone: displayPhone,
            messengerUri: messengerUri,
          ),
        );
      },
    );
  }
}

/// Разбор контактов и bottom sheet выбора способа связи.
class CustomerSupportContactUi {
  CustomerSupportContactUi._();

  static String? displayPhoneLine(CustomerSupportContact contact) {
    final phone = contact.phone?.trim();
    if (phone != null && phone.isNotEmpty) return phone;

    final messenger = contact.messengerContact?.trim() ?? '';
    if (messenger.isEmpty) return null;
    if (_looksLikeUrl(messenger) || messenger.startsWith('@')) return null;

    final digits = _firstPhoneDigits(messenger);
    if (digits != null && digits.length >= 8) {
      return _formatKrPhone(digits);
    }
    return null;
  }

  static String? resolvePhoneDigits(CustomerSupportContact contact) {
    final fromPhone = _firstPhoneDigits(contact.phone);
    if (fromPhone != null) return fromPhone;

    final messenger = contact.messengerContact?.trim() ?? '';
    if (messenger.isEmpty) return null;
    if (_looksLikeUrl(messenger) || messenger.startsWith('@')) return null;
    return _firstPhoneDigits(messenger);
  }

  static Uri? resolveMessengerUri(CustomerSupportContact contact) {
    if (contact.isAdminFallback) return null;
    final raw = contact.messengerContact?.trim() ?? '';
    if (raw.isEmpty) return null;

    final lower = raw.toLowerCase();
    if (lower.startsWith('http://') || lower.startsWith('https://')) {
      return Uri.tryParse(raw);
    }
    if (raw.startsWith('@')) {
      final username = raw.substring(1).trim();
      if (username.isEmpty) return null;
      return Uri.parse('https://t.me/$username');
    }
    return null;
  }

  static String? toWhatsAppIntlDigits(String digits) {
    var d = digits.replaceAll(RegExp(r'\D'), '');
    if (d.isEmpty) return null;
    if (d.startsWith('82') && d.length >= 10) return d;
    if (d.startsWith('0')) d = d.substring(1);
    if (d.length >= 9 && d.length <= 11) return '82$d';
    if (d.length >= 8) return d;
    return null;
  }

  static final RegExp _krPhoneSnippet = RegExp(
    r'(?:\+?82[\s-]?)?0\d{1,2}[\s-]?\d{3,4}[\s-]?\d{4}',
  );

  static String? _firstPhoneDigits(String? raw) {
    if (raw == null) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;

    final match = _krPhoneSnippet.firstMatch(trimmed);
    if (match != null) {
      return _digitsOnly(match.group(0)!);
    }

    final first = trimmed.split(RegExp(r'[/|,\s]+')).first.trim();
    if (first.isEmpty) return null;
    return _digitsOnly(first);
  }

  static String? _digitsOnly(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^\d+]'), '').replaceAll('+', '');
    if (digits.length < 8) return null;
    return digits;
  }

  static bool _looksLikeUrl(String value) {
    final lower = value.toLowerCase();
    return lower.startsWith('http://') ||
        lower.startsWith('https://') ||
        lower.contains('wa.me') ||
        lower.contains('t.me/');
  }

  static String _formatKrPhone(String digits) {
    if (digits.length == 11 && digits.startsWith('010')) {
      return '${digits.substring(0, 3)}-${digits.substring(3, 7)}-${digits.substring(7)}';
    }
    return digits;
  }
}

class CustomerSupportContactSheet extends StatelessWidget {
  const CustomerSupportContactSheet({
    super.key,
    required this.contact,
    required this.phoneDigits,
    required this.displayPhone,
    required this.messengerUri,
  });

  final CustomerSupportContact contact;
  final String? phoneDigits;
  final String? displayPhone;
  final Uri? messengerUri;

  String _tr(BuildContext context, String key) =>
      supportTr(key, context.langCode);

  String _contactName(BuildContext context) {
    if (contact.isAdminFallback) {
      return supportTr(SupportStringKeys.contactBrandSupportTitle, context.langCode);
    }
    final name = contact.sellerName?.trim();
    if (name != null && name.isNotEmpty) return name;
    return supportTr(SupportStringKeys.contactSellerFallback, context.langCode);
  }

  Future<void> _launchExternal(BuildContext context, Uri uri) async {
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_tr(context, SupportStringKeys.contactUnavailable))),
      );
    }
  }

  Future<void> _copyNumber(BuildContext context) async {
    final lang = context.langCode;
    final toCopy = displayPhone ?? phoneDigits ?? '';
    if (toCopy.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: toCopy));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          supportTrFormat(
            SupportStringKeys.contactCopied,
            lang,
            {'name': _contactName(context), 'contact': toCopy},
          ),
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.langCode;
    final title = contact.isAdminFallback
        ? supportTr(SupportStringKeys.contactBrandSupportTitle, lang)
        : supportTrFormat(
            SupportStringKeys.contactYourConsultant,
            lang,
            {'name': _contactName(context)},
          );

    final hasPhone = phoneDigits != null && phoneDigits!.length >= 8;
    final waDigits =
        hasPhone ? CustomerSupportContactUi.toWhatsAppIntlDigits(phoneDigits!) : null;
    final showMessenger =
        !contact.isAdminFallback && messengerUri != null;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            style: AppTypography.heading(fontSize: 18),
          ),
          if (displayPhone != null && displayPhone!.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              _tr(context, SupportStringKeys.contactPhoneLabel),
              style: AppTypography.productMeta().copyWith(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              displayPhone!,
              style: AppTypography.caption(fontWeight: FontWeight.w700)
                  .copyWith(fontSize: 17),
            ),
          ],
          const SizedBox(height: 20),
          if (hasPhone) ...[
            _ContactActionTile(
              icon: Icons.phone_outlined,
              label: _tr(context, SupportStringKeys.contactCallAction),
              onTap: () => _launchExternal(
                context,
                Uri(scheme: 'tel', path: phoneDigits),
              ),
            ),
            const SizedBox(height: 10),
            _ContactActionTile(
              icon: Icons.sms_outlined,
              label: _tr(context, SupportStringKeys.contactSmsAction),
              onTap: () => _launchExternal(
                context,
                Uri(scheme: 'sms', path: phoneDigits),
              ),
            ),
            const SizedBox(height: 10),
            if (waDigits != null)
              _ContactActionTile(
                icon: Icons.chat_outlined,
                label: _tr(context, SupportStringKeys.contactWhatsAppAction),
                onTap: () => _launchExternal(
                  context,
                  Uri.parse('https://wa.me/$waDigits'),
                ),
              ),
            if (waDigits != null) const SizedBox(height: 10),
          ],
          _ContactActionTile(
            icon: Icons.copy_outlined,
            label: _tr(context, SupportStringKeys.contactCopyForTgKakao),
            onTap: () => _copyNumber(context),
            enabled: displayPhone != null || phoneDigits != null,
          ),
          if (showMessenger) ...[
            const SizedBox(height: 10),
            _ContactActionTile(
              icon: Icons.open_in_new_outlined,
              label: _tr(context, SupportStringKeys.contactOpenMessengerAction),
              onTap: () => _launchExternal(context, messengerUri!),
            ),
          ],
        ],
      ),
    );
  }
}

class _ContactActionTile extends StatelessWidget {
  const _ContactActionTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.enabled = true,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton.icon(
        onPressed: enabled ? onTap : null,
        icon: Icon(icon, size: 22),
        label: Text(
          label,
          style: AppTypography.caption(fontWeight: FontWeight.w600)
              .copyWith(fontSize: 15),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.cardBackground,
          foregroundColor: AppColors.textPrimary,
          disabledBackgroundColor: AppColors.cardBackground.withValues(alpha: 0.5),
          elevation: 0,
          alignment: Alignment.centerLeft,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: AppColors.border),
          ),
        ),
      ),
    );
  }
}