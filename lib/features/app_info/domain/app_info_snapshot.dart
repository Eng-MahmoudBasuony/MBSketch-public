import 'app_version.dart';
import 'release_entry.dart';

sealed class InstalledVersionStatus {
  const InstalledVersionStatus();

  factory InstalledVersionStatus.fromVersion(AppVersion? version) =>
      switch (version) {
        null => const InstalledVersionUnavailable(),
        final value => InstalledVersionAvailable(value),
      };

  String? get fullVersion;
}

final class InstalledVersionAvailable extends InstalledVersionStatus {
  const InstalledVersionAvailable(this.version);
  final AppVersion version;

  @override
  String get fullVersion => version.fullVersion;
}

final class InstalledVersionUnavailable extends InstalledVersionStatus {
  const InstalledVersionUnavailable();

  @override
  String? get fullVersion => null;
}

/// Prepared once per load; UI does not choose identity from catalog order.
class AppInfoSnapshot {
  factory AppInfoSnapshot({
    required AppVersion? installedVersion,
    required List<ReleaseEntry> releases,
  }) {
    final current = _matchingRelease(installedVersion, releases);
    return AppInfoSnapshot._(
      installed: InstalledVersionStatus.fromVersion(installedVersion),
      releases: List.unmodifiable(releases),
      currentRelease: current,
      archive: List.unmodifiable(
        releases.where((entry) => !identical(entry, current)),
      ),
    );
  }

  const AppInfoSnapshot._({
    required this.installed,
    required this.releases,
    required this.currentRelease,
    required this.archive,
  });

  final InstalledVersionStatus installed;
  final List<ReleaseEntry> releases;
  final ReleaseEntry? currentRelease;
  final List<ReleaseEntry> archive;

  bool get historyUnavailable => releases.isEmpty;

  static ReleaseEntry? _matchingRelease(
    AppVersion? installed,
    List<ReleaseEntry> releases,
  ) {
    if (installed == null) return null;
    return releases.where((entry) => entry.matches(installed)).firstOrNull;
  }
}
