import '../features/export_session/domain/export_delivery_result.dart';

/// A failed encoder still owns its staging resources. Stop and join its writer
/// before deleting them. Report cleanup separately without replacing the
/// original cancellation/encoding failure.
Future<void> cleanupExportStaging({
  required Future<void> Function() removeStaging,
  Future<void> Function()? stopEncoder,
  Object? primaryError,
}) async {
  Object? failure;
  StackTrace? failureStack;
  if (stopEncoder != null) {
    try {
      await stopEncoder();
    } catch (error, stack) {
      failure = error;
      failureStack = stack;
    }
  }
  if (failure == null) {
    try {
      await removeStaging();
    } catch (error, stack) {
      failure = error;
      failureStack = stack;
    }
  }
  if (failure != null) {
    if (primaryError is ExportDeliveryFailure) {
      throw ExportDeliveryFailure(
        primaryError.error,
        primaryError.cleanupError,
      );
    }
    if (primaryError != null) {
      throw ExportDeliveryFailure(primaryError, failure);
    }
    Error.throwWithStackTrace(failure, failureStack!);
  }
}
