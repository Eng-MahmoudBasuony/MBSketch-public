import 'dart:io';

Future<String> projectPreviewRevision(String? path) async {
  if (path == null) return '';
  try {
    final stat = await File(path).stat();
    return '$path:${stat.type}:${stat.size}:${stat.modified.microsecondsSinceEpoch}';
  } catch (_) {
    return '$path:unavailable';
  }
}
