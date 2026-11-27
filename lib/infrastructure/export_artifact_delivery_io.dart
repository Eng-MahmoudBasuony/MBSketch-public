import 'dart:io';

import '../features/export_session/domain/export_delivery_result.dart';
import 'desktop_export_file_delivery.dart';
import 'export_file_delivery_io.dart';
import 'export_cancellation.dart';

Future<({ExportDeliveryResult result, Uri? location})> deliverNativeFile({
  required String sourcePath,
  required String fileName,
  required String mimeType,
  String? initialDirectory,
  ExportCancellation? cancellation,
}) async {
  cancellation?.check();
  if (Platform.isAndroid || Platform.isIOS) {
    final location = await saveNativeExportFile(
      sourcePath: sourcePath,
      fileName: fileName,
      mimeType: mimeType,
      initialDirectory: initialDirectory,
    );
    return (
      result: location == null
          ? const ExportDeliveryResult.cancelled()
          : const ExportDeliveryResult.saved(),
      location: location,
    );
  }
  final delivered = await saveDesktopExportFile(
    sourcePath: sourcePath,
    fileName: fileName,
    mimeType: mimeType,
    initialDirectory: initialDirectory,
    cancellation: cancellation,
  );
  return (
    result: delivered.location == null
        ? const ExportDeliveryResult.cancelled()
        : ExportDeliveryResult.saved(cleanupError: delivered.cleanupError),
    location: delivered.location,
  );
}
