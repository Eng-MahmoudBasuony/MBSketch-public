import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../domain/app_version.dart';
import '../domain/release_entry.dart';
import '../domain/repositories/app_info_repository.dart';

/// Reads package identity separately from the offline release-note archive.
class AppInfoRepositoryImpl implements AppInfoRepository {
  AppInfoRepositoryImpl({
    AssetBundle? bundle,
    Future<PackageInfo> Function()? readPackageInfo,
  }) : _bundle = bundle ?? rootBundle,
       _readPackageInfo = readPackageInfo ?? PackageInfo.fromPlatform;

  static const releaseHistoryAsset = 'assets/releases/history.json';
  final AssetBundle _bundle;
  final Future<PackageInfo> Function() _readPackageInfo;

  @override
  Future<AppVersion?> readInstalledVersion() async {
    try {
      final info = await _readPackageInfo();
      if (info.version.trim().isEmpty) return null;
      return AppVersion(version: info.version, buildNumber: info.buildNumber);
    } on Exception catch (error) {
      debugPrint('Installed package metadata unavailable: $error');
      return null;
    }
  }

  @override
  Future<List<ReleaseEntry>> readReleaseHistory() async {
    try {
      final decoded = jsonDecode(await _bundle.loadString(releaseHistoryAsset));
      if (decoded is! List ||
          decoded.any((entry) => entry is! Map<String, dynamic>)) {
        throw const FormatException('Invalid release history');
      }
      return List<ReleaseEntry>.unmodifiable(
        decoded.map(
          (entry) => ReleaseEntry.fromJson(entry as Map<String, dynamic>),
        ),
      );
    } on FormatException catch (error) {
      debugPrint('Bundled release history unavailable: $error');
      return const [];
    } on FlutterError catch (error) {
      debugPrint('Bundled release history unavailable: $error');
      return const [];
    }
  }
}
