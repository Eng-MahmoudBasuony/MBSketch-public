import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/video_annotation/domain/contracts/tracking_engine.dart';
import 'package:mbsketch/features/video_annotation/domain/tracking/tracking_session_cubit.dart';
import 'package:mbsketch/features/video_annotation/domain/frame_transform.dart';
import 'package:mbsketch/features/video_annotation/domain/tracking_path.dart';

class PendingOperation implements TrackingOperation {
  final completer = Completer<TrackingPath>();
  int cancellations = 0;
  @override
  Future<TrackingPath> get result => completer.future;
  @override
  void cancel() {
    cancellations++;
  }
}

class PendingEngine implements TrackingEngine {
  final jobs = <PendingOperation>[];
  @override
  TrackingOperation begin(TrackingRequest request) {
    final job = PendingOperation();
    jobs.add(job);
    return job;
  }
}

TrackingIdentity identity(String target) => TrackingIdentity(
  videoFingerprint: 'source',
  targetId: target,
  targetRevision: 0,
);
TrackingPath path(TrackingIdentity id) => TrackingPath(
  identity: id,
  samples: [
    TrackingSample(
      presentationTime: Duration.zero,
      status: TrackingStatus.valid,
      transform: FrameTransform.identity,
    ),
  ],
);
void main() {
  test(
    'source changes cancel owned jobs and reject late success and failure',
    () async {
      final engine = PendingEngine();
      final cubit = TrackingSessionCubit(engine, identity: identity('a'));
      final first = cubit.analyze(Duration.zero, const Duration(seconds: 1));
      cubit.replaceDraft(identity('b'));
      expect(engine.jobs.first.cancellations, 1);
      engine.jobs.first.completer.complete(path(identity('a')));
      expect(await first, isFalse);
      expect(cubit.state.identity, identity('b'));
      expect(cubit.state.path, isNull);
      final second = cubit.analyze(Duration.zero, const Duration(seconds: 1));
      final third = cubit.analyze(Duration.zero, const Duration(seconds: 1));
      engine.jobs[1].completer.completeError(StateError('old worker'));
      expect(await second, isFalse);
      expect(cubit.state.phase, TrackingAnalysisPhase.analyzing);
      engine.jobs[2].completer.complete(path(identity('b')));
      expect(await third, isTrue);
      expect(cubit.state.phase, TrackingAnalysisPhase.idle);
      expect(cubit.state.path!.samples, hasLength(1));
      expect(engine.jobs.map((j) => j.cancellations), [1, 1, 1]);
      await cubit.close();
    },
  );
  test('cancel and close retain draft without late emission; malformed result fails safely', () async {
    final engine = PendingEngine();
    final id = identity('a');
    final cubit = TrackingSessionCubit(engine, identity: id);
    final original = path(id);
    cubit.replaceDraft(id, path: original);
    final first = cubit.analyze(Duration.zero, const Duration(seconds: 1));
    engine.jobs.first.completer.complete(path(identity('wrong-target')));
    expect(await first, isFalse);
    expect(cubit.state.path, same(original));
    expect(cubit.state.phase, TrackingAnalysisPhase.failed);
    final second = cubit.analyze(Duration.zero, const Duration(seconds: 1));
    cubit.cancelAnalysis();
    expect(cubit.state.path, same(original));
    await cubit.close();
    engine.jobs[1].completer.completeError(StateError('cancelled'));
    expect(await second, isFalse);
    expect(engine.jobs[1].cancellations, 1);
  });
}
