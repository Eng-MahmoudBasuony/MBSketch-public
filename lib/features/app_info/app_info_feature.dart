import 'package:flutter/widgets.dart';

import 'data/app_info_repository_impl.dart';
import 'domain/use_cases/load_app_info.dart';
import 'presentation/app_info/app_info_cubit.dart';
import 'presentation/app_info/app_info_page.dart';
import 'presentation/navigation/app_info_navigation.dart';
import 'presentation/release_history/release_history_page.dart';

export 'presentation/navigation/app_info_navigation.dart'
    show AppInfoDestination;

/// Feature composition boundary: views and Cubits never create platform readers.
abstract final class AppInfoFeature {
  static AppInfoCubit createCubit() =>
      AppInfoCubit(LoadAppInfo(AppInfoRepositoryImpl()));

  static Future<void> openAbout(BuildContext context) => AppInfoNavigation.open(
    context,
    createCubit: createCubit,
    pageBuilder: (info) => AppInfoPage(info: info),
  );

  static Future<void> openHistory(BuildContext context) =>
      AppInfoNavigation.open(
        context,
        createCubit: createCubit,
        pageBuilder: (info) => ReleaseHistoryPage(info: info),
      );

  static Future<void> open(
    BuildContext context, {
    required AppInfoDestination destination,
  }) => switch (destination) {
    AppInfoDestination.about => openAbout(context),
    AppInfoDestination.history => openHistory(context),
  };
}
