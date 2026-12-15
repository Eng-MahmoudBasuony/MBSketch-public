import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/video_annotation/domain/contracts/tracking_engine.dart';
import 'package:mbsketch/features/video_annotation/domain/tracking/verified_tracking_engine.dart';
import 'package:mbsketch/features/video_annotation/domain/tracking_path.dart';

import 'video_document_test.dart' as fixture;
import 'video_import_test.dart' show Inspector;
import 'tracking_session_test.dart' show PendingEngine;

Future<void> turn() => Future<void>.delayed(Duration.zero);
void main() {
  test('source is verified before and after borrowed tracking; mismatched content never starts worker', () async {
    final inspector = Inspector(),
        native = PendingEngine(),
        source = fixture.source();
    final engine = VerifiedTrackingEngine(
      engine: native,
      inspector: inspector,
      resolveSource: (_) => source,
    );
    final request = TrackingRequest(
      identity: fixture.targetIdentity,
      start: fixture.us(0),
      end: fixture.us(100000),
    );
    final operation = engine.begin(request);
    inspector.operations.single.completion.complete(source);
    await turn();
    expect(native.jobs.length, 1);
    native.jobs.single.completer.complete(
      TrackingPath(
        identity: fixture.targetIdentity,
        samples: [fixture.sample(0)],
      ),
    );
    await turn();
    expect(inspector.operations.length, 2);
    inspector.operations.last.completion.complete(source);
    expect((await operation.result).samples.length, 1);
    expect(native.jobs.single.cancellations, 1);
    final rejected = engine.begin(request);
    final failure = expectLater(rejected.result, throwsStateError);
    inspector.operations.last.completion.complete(
      fixture.source(fingerprint: 'different'),
    );
    await failure;
    expect(native.jobs.length, 1);
  });
  test('cancelled inspection rejects late success without launching analysis; changed post-source rejects result', () async {
    final inspector = Inspector(), native = PendingEngine();
    var source = fixture.source();
    final engine = VerifiedTrackingEngine(
      engine: native,
      inspector: inspector,
      resolveSource: (_) => source,
    );
    final request = TrackingRequest(
      identity: fixture.targetIdentity,
      start: fixture.us(0),
      end: fixture.us(100000),
    );
    final cancelled = engine.begin(request);
    final cancellation = expectLater(cancelled.result, throwsStateError);
    cancelled.cancel();
    cancelled.cancel();
    expect(inspector.operations.single.cancellations, 1);
    inspector.operations.single.completion.complete(source);
    await cancellation;
    expect(native.jobs, isEmpty);
    final changed = engine.begin(request);
    final failure = expectLater(changed.result, throwsStateError);
    inspector.operations.last.completion.complete(source);
    await turn();
    native.jobs.single.completer.complete(
      TrackingPath(
        identity: fixture.targetIdentity,
        samples: [fixture.sample(0)],
      ),
    );
    await turn();
    source = fixture
        .source(); // Same content, but a replaced source owner is stale.
    inspector.operations.last.completion.complete(source);
    await failure;
    expect(native.jobs.single.cancellations, 1);
  });
}
