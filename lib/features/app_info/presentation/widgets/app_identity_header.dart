import 'package:flutter/material.dart';

import '../../../../l10n/app_strings.dart';
import '../../domain/app_info_snapshot.dart';
import '../../../design_system/presentation/branding/brand_logo.dart';
import '../../../design_system/presentation/typography/app_text.dart';
import 'installed_version_badges.dart';

class AppIdentityHeader extends StatelessWidget {
  const AppIdentityHeader({super.key, required this.installedVersion});
  final InstalledVersionStatus installedVersion;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: colors.primaryContainer.withValues(alpha: .35),
        border: Border.all(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const BrandLogo(size: 72, showName: false),
          const SizedBox(height: 16),
          const BrandWordmark(fontSize: 34),
          const SizedBox(height: 8),
          AppText(context.l10n.bringIdeasLifeOneStrokeAtTime),
          const SizedBox(height: 16),
          InstalledVersionBadges(status: installedVersion),
        ],
      ),
    );
  }
}
