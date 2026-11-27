enum ExportDeliveryKind { saved, downloadStarted, cancelled }

/// Browser initiation is not proof that a user saved a file to disk. Cleanup
/// warnings are separate from a destination that has already been committed.
class ExportDeliveryResult {
  const ExportDeliveryResult.saved({this.cleanupError, this.preferenceError})
    : kind = ExportDeliveryKind.saved;
  const ExportDeliveryResult.downloadStarted({this.preferenceError})
    : kind = ExportDeliveryKind.downloadStarted,
      cleanupError = null;
  const ExportDeliveryResult.cancelled()
    : kind = ExportDeliveryKind.cancelled,
      cleanupError = null,
      preferenceError = null;
  final ExportDeliveryKind kind;
  final Object? cleanupError, preferenceError;
}

/// Preserve a primary encoding/delivery failure and its separate cleanup issue.
class ExportDeliveryFailure implements Exception {
  const ExportDeliveryFailure(this.error, this.cleanupError);
  final Object error, cleanupError;
  @override
  String toString() => error.toString();
}
