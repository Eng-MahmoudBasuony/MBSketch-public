import 'dart:async';

import '../app_info_snapshot.dart';
import '../repositories/app_info_repository.dart';

/// Shared by About and release-history entry points; both sources start together.
class LoadAppInfo {
  const LoadAppInfo(this._repository);
  final AppInfoRepository _repository;

  Future<AppInfoSnapshot> call() async {
    final (installed, releases) = await (
      _repository.readInstalledVersion(),
      _repository.readReleaseHistory(),
    ).wait;
    return AppInfoSnapshot(installedVersion: installed, releases: releases);
  }
}
