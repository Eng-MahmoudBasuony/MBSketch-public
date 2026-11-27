import 'dart:io';
import 'dart:typed_data';

import '../features/export_session/domain/export_artifact.dart';

/// Owns the encoder staging directory after successful finalization. It stays
/// alive through destination selection/copy; no complete-video read is needed.
class FileExportArtifact implements ExportArtifact {
  FileExportArtifact({required this.path, required Directory stagingDirectory})
    : _directory = stagingDirectory;
  final String path;
  final Directory _directory;
  Future<void>? _cleanup;
  bool _disposed = false;
  @override
  Uint8List? get bytes => null;
  @override
  String get filePath => path;
  @override
  Future<Uint8List> readAsBytes() async {
    if (_disposed || _cleanup != null) {
      throw StateError('Export artifact is disposed.');
    }
    return File(path).readAsBytes();
  }

  @override
  Future<void> dispose() {
    if (_disposed) return Future<void>.value();
    return _cleanup ??= _remove();
  }

  Future<void> _remove() async {
    try {
      if (await _directory.exists()) await _directory.delete(recursive: true);
      _disposed = true;
    } catch (_) {
      // A later owner close may retry a transient filesystem cleanup failure.
      _cleanup = null;
      rethrow;
    }
  }
}
