import '../app_version.dart';
import '../release_entry.dart';

/// Platform-independent inputs for installed identity and offline release notes.
abstract interface class AppInfoRepository {
  Future<AppVersion?> readInstalledVersion();
  Future<List<ReleaseEntry>> readReleaseHistory();
}
