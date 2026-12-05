import 'package:mbsketch/features/app_info/domain/app_version.dart';
import 'package:mbsketch/features/app_info/domain/release_entry.dart';
import 'package:mbsketch/features/app_info/domain/repositories/app_info_repository.dart';

class AppInfoTestRepository implements AppInfoRepository {
  AppInfoTestRepository({required this.version, required this.history});
  Future<AppVersion?> Function() version;
  Future<List<ReleaseEntry>> Function() history;
  int versionReads = 0, historyReads = 0;

  @override
  Future<AppVersion?> readInstalledVersion() {
    versionReads++;
    return version();
  }

  @override
  Future<List<ReleaseEntry>> readReleaseHistory() {
    historyReads++;
    return history();
  }
}

const oldRelease = ReleaseEntry(
  version: '1.0.0',
  build: 10,
  english: ['Original release'],
  arabic: ['الإصدار الأصلي'],
);
const newRelease = ReleaseEntry(
  version: '2.0.0',
  build: 20,
  english: ['New release'],
  arabic: ['الإصدار الجديد'],
);
const installedVersion = AppVersion(version: '1.0.0', buildNumber: '10');
