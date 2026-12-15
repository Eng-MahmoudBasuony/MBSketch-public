import '../contracts/tracking_engine.dart';
import '../contracts/video_inspector.dart';
import '../tracking_path.dart';
import '../video_source.dart';

/// Content verification owns its native inspection operations; both services
/// are borrowed. Verification surrounds analysis, never playback or rendering.
class VerifiedTrackingEngine implements TrackingEngine {
  VerifiedTrackingEngine({
    required this.engine,
    required this.inspector,
    required this.resolveSource,
  });
  final TrackingEngine engine;
  final VideoInspector inspector;
  final VideoSource Function(TrackingRequest) resolveSource;
  @override
  TrackingOperation begin(TrackingRequest request) =>
      _VerifiedOperation(this, request);
}

class _VerifiedOperation implements TrackingOperation {
  _VerifiedOperation(this.owner, this.request) {
    result = _run();
  }
  final VerifiedTrackingEngine owner;
  final TrackingRequest request;
  VideoInspection? _inspection;
  TrackingOperation? _analysis;
  bool _cancelled = false;
  @override
  late final Future<TrackingPath> result;
  @override
  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    _inspection?.cancel();
    _analysis?.cancel();
  }

  void _check(VideoSource source) {
    if (_cancelled) throw StateError('Tracking verification cancelled.');
    if (!identical(owner.resolveSource(request), source) ||
        request.identity.videoFingerprint != source.fingerprint) {
      throw StateError('Tracking source changed during verification.');
    }
  }

  Future<void> _verify(VideoSource source) async {
    _check(source);
    final operation = owner.inspector.inspect(source.path);
    _inspection = operation;
    try {
      final verified = await operation.result;
      _check(source);
      if (!source.sameContent(verified)) {
        throw StateError('Tracking source content changed.');
      }
    } finally {
      if (identical(_inspection, operation)) _inspection = null;
    }
  }

  Future<TrackingPath> _run() async {
    try {
      final source = owner.resolveSource(request);
      await _verify(source);
      _check(source);
      final operation = owner.engine.begin(request);
      _analysis = operation;
      final path = await operation.result;
      _check(source);
      if (path.identity != request.identity) {
        throw StateError('Tracking engine returned a different target.');
      }
      await _verify(source);
      _check(source);
      return path;
    } finally {
      _analysis?.cancel();
      _analysis = null;
      _inspection?.cancel();
      _inspection = null;
    }
  }
}
