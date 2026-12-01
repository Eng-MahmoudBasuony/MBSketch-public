import 'app_version.dart';

/// Historical release notes. These do not identify the installed application.
class ReleaseEntry {
  const ReleaseEntry({
    required this.version,
    required this.english,
    required this.arabic,
    this.build,
  });

  factory ReleaseEntry.fromJson(Map<String, dynamic> json) {
    final version = json['version'];
    final build = json['build'];
    final english = json['en'];
    final arabic = json['ar'];
    if (version is! String ||
        version.trim().isEmpty ||
        (build != null && (build is! int || build <= 0)) ||
        english is! List ||
        english.any((line) => line is! String) ||
        arabic is! List ||
        arabic.any((line) => line is! String)) {
      throw const FormatException('Invalid release entry');
    }
    return ReleaseEntry(
      version: version,
      build: build as int?,
      english: List<String>.unmodifiable(english),
      arabic: List<String>.unmodifiable(arabic),
    );
  }

  final String version;
  final int? build;
  final List<String> english, arabic;

  bool matches(AppVersion installed) =>
      version == installed.version &&
      (build == null || build.toString() == installed.buildNumber);
}
