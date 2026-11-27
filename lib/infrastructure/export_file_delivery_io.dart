import 'package:flutter/services.dart';

/// File-backed Android/iOS delivery. The caller retains the source artifact
/// until this future completes; the native host never loads its bytes into Dart.
Future<Uri?> saveNativeExportFile({
  required String sourcePath,
  required String fileName,
  required String mimeType,
  String? initialDirectory,
}) async {
  if (sourcePath.isEmpty || sourcePath.contains('\u0000')) {
    throw ArgumentError.value(sourcePath, 'sourcePath');
  }
  final safeName = fileName
      .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1f]'), '_')
      .trim();
  if (safeName.isEmpty || safeName == '.' || safeName == '..') {
    throw ArgumentError.value(fileName, 'fileName');
  }
  if (mimeType.trim().isEmpty || mimeType.contains(RegExp(r'[\r\n\x00]'))) {
    throw ArgumentError.value(mimeType, 'mimeType');
  }
  final result = await const MethodChannel('mbsketch/export-file')
      .invokeMethod<String>('save', {
        'sourcePath': sourcePath,
        'fileName': safeName,
        'mimeType': mimeType,
        'initialDirectory': ?initialDirectory,
      });
  if (result == null) return null;
  final uri = Uri.tryParse(result);
  if (uri == null || !['file', 'content'].contains(uri.scheme)) {
    throw PlatformException(code: 'invalid_export_destination');
  }
  return uri;
}
