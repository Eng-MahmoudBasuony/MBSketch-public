import 'dart:typed_data';

import 'export_delivery_result.dart';

/// An encoded output with one owner. Delivery borrows it until its Future
/// completes; the owner then disposes temporary resources on every outcome.
abstract interface class ExportArtifact {
  Uint8List? get bytes;
  String? get filePath;

  /// Compatibility only. Production native delivery uses [filePath] instead.
  Future<Uint8List> readAsBytes();
  Future<void> dispose();
}

class MemoryExportArtifact implements ExportArtifact {
  MemoryExportArtifact(Uint8List bytes) : _bytes = bytes;
  Uint8List? _bytes;
  @override
  Uint8List? get bytes => _bytes;
  @override
  String? get filePath => null;
  @override
  Future<Uint8List> readAsBytes() async =>
      _bytes ?? (throw StateError('Export artifact is disposed.'));
  @override
  Future<void> dispose() async => _bytes = null;
}

/// Preserve the existing byte-returning APIs without retaining native files.
Future<Uint8List> materializeExportArtifact(
  Future<ExportArtifact> pending,
) async {
  final ExportArtifact artifact;
  try {
    artifact = await pending;
  } on ExportDeliveryFailure catch (failure, stack) {
    // Older byte consumers keep their original error type/identity. Artifact
    // sessions retain the structured cleanup warning for product feedback.
    Error.throwWithStackTrace(failure.error, stack);
  }
  Object? primaryError;
  try {
    return await artifact.readAsBytes();
  } catch (error) {
    primaryError = error;
    rethrow;
  } finally {
    try {
      await artifact.dispose();
    } catch (_) {
      if (primaryError == null) rethrow;
    }
  }
}
