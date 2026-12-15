import 'package:flutter/widgets.dart';

import '../../../../app/di/app_info_dependencies.dart';
import '../../domain/app_info_snapshot.dart';
import '../navigation/app_info_navigation.dart';
import 'app_info_screen.dart';

export '../navigation/app_info_navigation.dart' show AppInfoDestination;

/// One feature entry; the route owns its loading view and injected reader.
abstract final class AppInfoRoute {
  static Future<void> open(
    BuildContext context, {
    AppInfoDestination destination = AppInfoDestination.about,
    Future<AppInfoSnapshot> Function()? load,
  }) => AppInfoNavigation.open(
    context,
    pageBuilder: (_) =>
        AppInfoScreen(destination: destination, load: load ?? loadAppInfo),
  );
}
