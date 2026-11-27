import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum PickerLocation { image, svg, audio, font, export, script }

/// Remembers only the parent folder for each picker category. File contents and
/// project data are never written to preferences.
class FilePickerMemory {
  FilePickerMemory({SharedPreferencesAsync? preferences})
    : _preferences = preferences ?? SharedPreferencesAsync();

  final SharedPreferencesAsync _preferences;

  static const _formatKey = 'mbsketch.picker.lastExportFormat';

  String _directoryKey(PickerLocation location) =>
      'mbsketch.picker.${location.name}.directory';

  Future<String?> directory(PickerLocation location) async {
    if (kIsWeb) return null;
    final value = await _preferences.getString(_directoryKey(location));
    return value == null || value.trim().isEmpty ? null : value;
  }

  Future<void> rememberPath(PickerLocation location, String? path) async {
    if (kIsWeb || path == null) return;
    final parent = parentDirectory(path);
    if (parent != null) {
      await _preferences.setString(_directoryKey(location), parent);
    }
  }

  Future<PlatformFile?> pickFile(
    PickerLocation location, {
    required List<String> extensions,
  }) async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: extensions,
      initialDirectory: await directory(location),
    );
    await rememberPath(location, file?.path);
    return file;
  }

  Future<List<PlatformFile>> pickFiles(
    PickerLocation location, {
    required List<String> extensions,
  }) async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: extensions,
      initialDirectory: await directory(location),
    );
    if (files.isNotEmpty) await rememberPath(location, files.first.path);
    return files;
  }

  Future<Uri?> saveFile({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
  }) async {
    final result = await FilePicker.saveFile(
      fileName: fileName,
      bytes: bytes,
      mimeType: mimeType,
      initialDirectory: await directory(PickerLocation.export),
    );
    if (!kIsWeb && result != null && result.isScheme('file')) {
      await rememberPath(PickerLocation.export, result.toFilePath());
    }
    return result;
  }

  Future<String?> lastExportFormat() => _preferences.getString(_formatKey);

  Future<void> rememberExportFormat(String format) =>
      _preferences.setString(_formatKey, format);
}

@visibleForTesting
String? parentDirectory(String path) {
  final normalized = path.trim().replaceAll('\\', '/');
  final separator = normalized.lastIndexOf('/');
  if (separator < 1) return null;
  return normalized.substring(0, separator);
}
