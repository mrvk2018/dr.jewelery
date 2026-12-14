import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/app_constants.dart';
import '../../core/extensions/context_extensions.dart';
import '../../core/l10n/support_localizations.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';

/// Блок «Установить приложение» для Web PWA (Android + iOS Add to Home).
class InstallAppPromoCard extends StatelessWidget {
  const InstallAppPromoCard({super.key});

  @override
  Widget build(BuildContext context) {
    if (!kIsWeb) return const SizedBox.shrink();

    final lang = context.langCode;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            supportTr(SupportStringKeys.installAppTitle, lang),
            style: AppTypography.heading(fontSize: 18),
          ),
          const SizedBox(height: 12),
          _PlatformTile(
            icon: Icons.android,
            title: supportTr(SupportStringKeys.installAppAndroid, lang),
            subtitle: supportTr(SupportStringKeys.installAppAndroidHint, lang),
            onTap: () => launchUrl(
              Uri.parse(AppConstants.googlePlayStoreUrl),
              mode: LaunchMode.externalApplication,
            ),
          ),
          const SizedBox(height: 10),
          _PlatformTile(
            icon: Icons.phone_iphone,
            title: supportTr(SupportStringKeys.installAppIosTitle, lang),
            subtitle:
                '1. ${supportTr(SupportStringKeys.installAppIosStepShare, lang)}\n'
                '2. ${supportTr(SupportStringKeys.installAppIosStepHome, lang)}',
            onTap: null,
          ),
        ],
      ),
    );
  }
}

class _PlatformTile extends StatelessWidget {
  const _PlatformTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final child = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: AppColors.primary, size: 28),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppTypography.caption(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: AppTypography.productMeta().copyWith(
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
        if (onTap != null)
          const Icon(Icons.open_in_new, size: 18, color: AppColors.textSecondary),
      ],
    );

    if (onTap == null) {
      return child;
    }

    return Material(
      color: AppColors.background,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(padding: const EdgeInsets.all(10), child: child),
      ),
    );
  }
}