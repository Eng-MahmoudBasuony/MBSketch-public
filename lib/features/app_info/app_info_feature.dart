import 'package:flutter/widgets.dart';

import 'data/app_info_repository_impl.dart';
import 'domain/app_info_snapshot.dart';
import 'domain/use_cases/load_app_info.dart';
import 'presentation/app_info/app_info_screen.dart';
import 'presentation/navigation/app_info_navigation.dart';

export 'presentation/navigation/app_info_navigation.dart'
    show AppInfoDestination;

/// One feature entry; the route owns its loading view and injected reader.
abstract final class AppInfoFeature {
  static Future<void> open(
    BuildContext context, {
    AppInfoDestination destination = AppInfoDestination.about,
    Future<AppInfoSnapshot> Function()? load,
  }) => AppInfoNavigation.open(
    context,
    pageBuilder: (_) =>
        AppInfoScreen(destination: destination, load: load ?? _load),
  );

  static Future<AppInfoSnapshot> _load() =>
      LoadAppInfo(AppInfoRepositoryImpl())();
}
