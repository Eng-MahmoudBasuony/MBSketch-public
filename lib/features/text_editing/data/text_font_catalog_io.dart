import 'dart:io';
import 'dart:typed_data';

/// File-backed faces can be embedded in documents; collections are excluded
/// because the outline parser accepts individual TTF/OTF faces only.
Future<List<(String, String)>> availableTextFonts() async {
  final home = Platform.environment['HOME'];
  final roots = Platform.isMacOS
      ? [
          '/System/Library/Fonts',
          '/Library/Fonts',
          if (home != null) '$home/Library/Fonts',
        ]
      : Platform.isWindows
      ? ['${Platform.environment['WINDIR'] ?? r'C:\Windows'}\\Fonts']
      : Platform.isLinux
      ? [
          '/usr/share/fonts',
          '/usr/local/share/fonts',
          if (home != null) '$home/.local/share/fonts',
        ]
      : <String>[];
  final found = <(String, String)>[];
  for (final root in roots) {
    try {
      await for (final file in Directory(
        root,
      ).list(recursive: true, followLinks: false)) {
        if (file is File &&
            RegExp(r'\.(ttf|otf)$', caseSensitive: false).hasMatch(file.path)) {
          found.add((
            file.uri.pathSegments.last.replaceFirst(RegExp(r'\.[^.]+$'), ''),
            file.path,
          ));
        }
      }
    } on FileSystemException {
      /* Fonts outside sandbox remain importable. */
    }
  }
  found.sort((a, b) => a.$1.toLowerCase().compareTo(b.$1.toLowerCase()));
  return found;
}

Future<Uint8List> readTextFont(String path) async {
  final file = File(path);
  if (await file.length() > 32 * 1024 * 1024) {
    throw const FormatException('Font file is too large.');
  }
  return file.readAsBytes();
}
