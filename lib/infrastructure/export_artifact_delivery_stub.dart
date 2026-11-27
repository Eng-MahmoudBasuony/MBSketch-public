import '../features/export_session/domain/export_delivery_result.dart';
import 'export_cancellation.dart';

Future<({ExportDeliveryResult result, Uri? location})> deliverNativeFile({
  required String sourcePath,
  required String fileName,
  required String mimeType,
  String? initialDirectory,
  ExportCancellation? cancellation,
}) async => throw UnsupportedError('Native file delivery is unavailable.');
