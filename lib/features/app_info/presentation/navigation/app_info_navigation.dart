import 'package:flutter/material.dart';

import '../../../../l10n/app_strings.dart';
import '../../domain/app_info_snapshot.dart';
import '../app_info/app_info_cubit.dart';
import '../release_history/release_history_page.dart';

enum AppInfoDestination { about, history }

/// Presentation effects and the lifetime of an explicitly created load session.
abstract final class AppInfoNavigation {
  static Future<void> open(
    BuildContext context, {
    required AppInfoCubit Function() createCubit,
    required Widget Function(AppInfoSnapshot) pageBuilder,
  }) async {
    final cubit = createCubit();
    try {
      final info = await cubit.load();
      if (!context.mounted || cubit.isClosed) return;
      await Navigator.of(context)
          .push<void>(MaterialPageRoute(builder: (_) => pageBuilder(info)));
    } finally {
      await cubit.close();
    }
  }

  static Future<void> showHistory(BuildContext context, AppInfoSnapshot info) =>
      Navigator.of(context).push<void>(
        MaterialPageRoute(builder: (_) => ReleaseHistoryPage(info: info)),
      );

  static void showLicenses(
    BuildContext context,
    InstalledVersionStatus installed,
  ) => showLicensePage(
    context: context,
    applicationName: 'MBSketch',
    applicationVersion: installed.fullVersion,
    applicationLegalese:
        context.l10n.mbsketchLicensedUnderAgpl30SomeBundledAssetsAlsoAppearOpen,
  );
}
