import 'package:flutter/material.dart';

import '../../../../l10n/app_strings.dart';
import '../../../design_system/presentation/dialog_completion.dart';
import '../../domain/app_info_snapshot.dart';
import '../release_history/release_history_page.dart';

enum AppInfoDestination { about, history }

enum _AppInfoRoute { entry, history, licenses }

/// Presentation effects only. Weak navigator keys do not retain closed apps.
abstract final class AppInfoNavigation {
  static final _pending = Expando<Set<_AppInfoRoute>>();

  static Future<void> open(
    BuildContext context, {
    required WidgetBuilder pageBuilder,
  }) => _pushOnce(context, _AppInfoRoute.entry, pageBuilder);

  static Future<void> showHistory(BuildContext context, AppInfoSnapshot info) =>
      _pushOnce(
        context,
        _AppInfoRoute.history,
        (_) => ReleaseHistoryPage(info: info),
      );

  static Future<void> showLicenses(
    BuildContext context,
    InstalledVersionStatus installed,
  ) {
    if (!context.mounted) return Future.value();
    final themes = InheritedTheme.capture(
      from: context,
      to: Navigator.of(context).context,
    );
    final legalese =
        context.l10n.mbsketchLicensedUnderAgpl30SomeBundledAssetsAlsoAppearOpen;
    return _pushOnce(
      context,
      _AppInfoRoute.licenses,
      (_) => themes.wrap(
        LicensePage(
          applicationName: 'MBSketch',
          applicationVersion: installed.fullVersion,
          applicationLegalese: legalese,
        ),
      ),
    );
  }

  static Future<void> _pushOnce(
    BuildContext context,
    _AppInfoRoute destination,
    WidgetBuilder builder,
  ) async {
    if (!context.mounted) return;
    final navigator = Navigator.of(context);
    final pending = _pending[navigator] ??= <_AppInfoRoute>{};
    if (!pending.add(destination)) return;
    try {
      final route = MaterialPageRoute<void>(builder: builder);
      // The shared transition completion also covers Navigator disposal.
      await waitForDialogCompletion<void>(route, navigator.push<void>(route));
    } finally {
      pending.remove(destination);
    }
  }
}
