/// Identity of the running package, including any build-time overrides.
class AppVersion {
  const AppVersion({required this.version, required this.buildNumber});

  final String version;
  final String buildNumber;

  String get fullVersion =>
      buildNumber.isEmpty ? version : '$version+$buildNumber';
}
