import '../support/async_test_driver.dart';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/video_annotation/presentation/workspace/video_workspace_session.dart';
import 'package:mbsketch/features/video_annotation/domain/tracking/video_tracking_review.dart';
import 'package:mbsketch/features/video_annotation/domain/contracts/tracking_engine.dart';
import 'package:mbsketch/features/video_annotation/domain/tracking_path.dart';
import 'package:mbsketch/features/video_annotation/domain/frame_transform.dart';
import 'package:mbsketch/features/video_annotation/presentation/tracking_review/video_tracking_review_dialog.dart';
import 'package:mbsketch/features/drawing/presentation/drawing_canvas/drawing_surface.dart';
import 'package:mbsketch/features/drawing/domain/drawing_stroke.dart';

import 'video_ink_plan_test.dart' as fixture;
import 'video_playback_cubit_test.dart' as fake;
import 'video_workspace_session_test.dart' show SilentMixer;

class _Engine implements TrackingEngine {
  @override
  TrackingOperation begin(TrackingRequest request) => _Operation(request);
}

class _Operation implements TrackingOperation {
  _Operation(this.request);
  final TrackingRequest request;
  @override
  Future<TrackingPath> get result async => TrackingPath(
    identity: request.identity,
    samples: [
      TrackingSample(
        presentationTime: request.start,
        status: TrackingStatus.valid,
        transform: FrameTransform.identity,
      ),
    ],
  );
  @override
  void cancel() {}
}

void main() {
  for (final direction in TextDirection.values) {
    testWidgets(
      'tracking review $direction applies one independent history step and releases its draft',
      (tester) async {
        late VideoWorkspaceSession session;
        await tester.runAsync(() async {
          session = VideoWorkspaceSession(
            document: fixture.fixture(),
            player: fake.Player(),
            mixer: SilentMixer(),
          );
          await session.ready;
        });
        late VideoTrackingReview review;
        bool? applied;
        await tester.pumpWidget(
          MaterialApp(
            home: Directionality(
              textDirection: direction,
              child: Builder(
                builder: (context) => TextButton(
                  onPressed: () async {
                    review = VideoTrackingReview.existingTarget(
                      owner: session.document,
                      engine: _Engine(),
                      targetId: 'target',
                    );
                    applied = await showVideoTrackingReviewDialog(
                      context,
                      session: session,
                      review: review,
                    );
                  },
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        expect(
          tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
          isNull,
        );
        await (() async {
          await tester.tap(find.text('Analyse interval'));
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
        })();
        await tester.pumpAndSettle();
        expect(session.document.state.revision, 0);
        expect(
          tester.getRect(find.text('Correct target on this frame')).bottom,
          lessThan(520),
        );
        await tester.tap(find.text('Correct target on this frame'));
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          tester
              .widget<DrawingSurface>(find.byType(DrawingSurface))
              .onStroke(
                DrawingStroke(
                  tool: DrawingTool.rectangle,
                  style: const DrawingStyle(),
                  points: const [Offset(150, 220), Offset(450, 260)],
                ),
              );
          await Future<void>.delayed(const Duration(milliseconds: 50));
        });
        await tester.pumpAndSettle();
        expect(session.document.state.revision, 0);
        expect(
          review.analysis.state.path!.samples.single.origin,
          TrackingSampleOrigin.manual,
        );
        expect(
          tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
          isNotNull,
        );
        await tester.tap(find.text('Apply'));
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await Future<void>.delayed(Duration.zero);
        });
        expect(applied, isTrue);
        expect(session.document.state.revision, 1);
        expect(review.analysis.isClosed, isTrue);
        session.document.undo();
        expect(
          session.document.state.document.targets.single.path!.samples.length,
          3,
        );
        await tester.pumpWidget(const SizedBox());
        await disposeWidgetFixture(tester, session.close);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
