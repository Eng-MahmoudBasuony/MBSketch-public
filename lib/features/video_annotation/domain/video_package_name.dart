import 'dart:convert';

/// A cross-platform folder component, never a path. Leave room for the package
/// suffix below common 255-byte filesystem component limits.
abstract final class VideoPackageName {
  static const extension = '.mbsketch-video-package';
  static const maxNameBytes = 200;
  static bool valid(String value) =>
      value.isNotEmpty &&
      value == value.trim() &&
      value != '.' &&
      value != '..' &&
      !value.endsWith('.') &&
      !RegExp(r'[<>:"/\\|?*\x00-\x1f]').hasMatch(value) &&
      !RegExp(
        r'^(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])(?:\.|$)',
        caseSensitive: false,
      ).hasMatch(value) &&
      utf8.encode(value).length <= maxNameBytes;
}
