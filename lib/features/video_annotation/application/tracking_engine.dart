import '../domain/tracking_path.dart';

class TrackingRequest {
  TrackingRequest({
    required this.identity,
    required this.start,
    required this.end,
  }) {
    if (start.isNegative || end <= start) {
      throw ArgumentError('Invalid tracking analysis interval.');
    }
  }
  final TrackingIdentity identity;
  final Duration start, end;
}

/// External analysis boundary. The operation owns its worker/native resources;
/// cancellation must be idempotent and release them even after completion.
abstract interface class TrackingOperation {
  Future<TrackingPath> get result;
  void cancel();
}

/// Borrowed by a draft session; the composition root owns the engine lifetime.
abstract interface class TrackingEngine {
  TrackingOperation begin(TrackingRequest request);
}
