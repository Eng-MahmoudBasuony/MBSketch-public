import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../features/export_session/domain/export_artifact.dart';
import '../features/export_session/domain/export_delivery_result.dart';
import 'export_artifact_delivery.dart';
import 'export_cancellation.dart';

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

  /// Native videos remain files through delivery. Web/PNG artifacts retain the
  /// existing byte-based picker path and browser memory guards.
  Future<ExportDeliveryResult> saveArtifact({
    required String fileName,
    required ExportArtifact artifact,
    required String mimeType,
    String? format,
    ExportCancellation? cancellation,
  }) async {
    cancellation?.check();
    final initialDirectory = await directory(PickerLocation.export);
    cancellation?.check();
    final path = artifact.filePath;
    final ExportDeliveryResult result;
    final Uri? location;
    if (path != null) {
      final delivered = await deliverNativeFile(
        sourcePath: path,
        fileName: fileName,
        mimeType: mimeType,
        initialDirectory: initialDirectory,
        cancellation: cancellation,
      );
      result = delivered.result;
      location = delivered.location;
    } else {
      final bytes = artifact.bytes;
      if (bytes == null) throw StateError('Export artifact is disposed.');
      location = await FilePicker.saveFile(
        fileName: fileName,
        bytes: bytes,
        mimeType: mimeType,
        initialDirectory: initialDirectory,
      );
      result = kIsWeb
          ? const ExportDeliveryResult.downloadStarted()
          : location == null
          ? const ExportDeliveryResult.cancelled()
          : const ExportDeliveryResult.saved();
    }
    if (result.kind == ExportDeliveryKind.cancelled) return result;
    Object? preferenceError;
    try {
      if (location != null && location.isScheme('file')) {
        await rememberPath(PickerLocation.export, location.toFilePath());
      }
      if (format != null) await rememberExportFormat(format);
    } catch (error) {
      // The destination/browser handoff already succeeded. Preference failures
      // are a separate warning and cannot turn that outcome into a failed save.
      preferenceError = error;
    }
    return result.kind == ExportDeliveryKind.downloadStarted
        ? ExportDeliveryResult.downloadStarted(preferenceError: preferenceError)
        : ExportDeliveryResult.saved(
            cleanupError: result.cleanupError,
            preferenceError: preferenceError,
          );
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
