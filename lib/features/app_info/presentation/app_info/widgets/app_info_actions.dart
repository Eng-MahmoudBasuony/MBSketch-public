import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../domain/app_info_snapshot.dart';
import '../../navigation/app_info_navigation.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

class AppInfoActions extends StatelessWidget {
  const AppInfoActions({super.key, required this.info});
  final AppInfoSnapshot info;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.history),
        title: AppText(context.l10n.whatSNew),
        subtitle: AppText(context.l10n.exploreReleaseCompleteRecordedHistory),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => AppInfoNavigation.showHistory(context, info),
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.description_outlined),
        title: AppText(context.l10n.openSourceLicenses),
        onTap: () => AppInfoNavigation.showLicenses(context, info.installed),
      ),
      const SizedBox(height: 16),
      AppText.caption(
        context.l10n.builtFlutterSourceNoticesAvailableOpenSourceLicenses,
      ),
    ],
  );
}
