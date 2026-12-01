import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/drawing/domain/drawing_geometry.dart';
import 'package:mbsketch/features/drawing/domain/drawing_stroke.dart';
import 'package:mbsketch/features/video_annotation/application/video_annotation_edits.dart';
import 'package:mbsketch/features/video_annotation/application/video_document_cubit.dart';
import 'package:mbsketch/features/video_annotation/domain/annotation_timing.dart';
import 'package:mbsketch/features/video_annotation/domain/frame_transform.dart';
import 'package:mbsketch/features/video_annotation/domain/tracking_path.dart';

import 'video_ink_plan_test.dart' as fixture;

void main() {
  test('manual correction and partial analysis preserve current neighbours and Undo', () async {
    final document = fixture.fixture();
    final cubit = VideoDocumentCubit(document);
    final identity = document.targets.single.identity;
    TrackingSample manual() => TrackingSample(
      presentationTime: fixture.ms(40),
      status: TrackingStatus.valid,
      transform: FrameTransform(1, 0, 3, 0, 1, 4),
      origin: TrackingSampleOrigin.manual,
    );
    expect(cubit.correctTracking('target', manual()), isTrue);
    final corrected = cubit.state.document;
    expect(cubit.correctTracking('target', manual()), isFalse);
    final path = TrackingPath(
      identity: identity,
      samples: [
        TrackingSample(
          presentationTime: fixture.ms(40),
          status: TrackingStatus.valid,
          transform: FrameTransform.identity,
        ),
      ],
    );
    expect(
      cubit.applyPartialTracking(
        path,
        start: fixture.ms(40),
        end: fixture.ms(90),
      ),
      isFalse,
    );
    final tail = TrackingPath(
      identity: identity,
      samples: [
        TrackingSample(
          presentationTime: fixture.ms(90),
          status: TrackingStatus.valid,
          transform: FrameTransform.identity,
        ),
      ],
    );
    expect(
      cubit.applyPartialTracking(
        tail,
        start: fixture.ms(90),
        end: fixture.ms(100),
      ),
      isTrue,
    );
    final current = cubit.state.document.targets.single.path!;
    expect(current.samples.length, 3);
    expect(
      current.sampleAtFrame(fixture.ms(40))!.origin,
      TrackingSampleOrigin.manual,
    );
    expect(
      current.sampleAtFrame(fixture.ms(0)),
      same(document.targets.single.path!.samples.first),
    );
    expect(current.sampleAtFrame(fixture.ms(90))!.status, TrackingStatus.valid);
    expect(cubit.state.document.annotations, same(document.annotations));
    cubit.undo();
    expect(cubit.state.document, same(corrected));
    cubit.undo();
    expect(cubit.state.document, same(document));
    final prior = cubit.state;
    expect(
      () => cubit.applyPartialTracking(
        path,
        start: fixture.ms(90),
        end: fixture.ms(100),
      ),
      throwsArgumentError,
    );
    expect(cubit.state, same(prior));
    await cubit.close();
  });
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'scroll/zoom drawing returns to anchor and commits one reversible step',
    () async {
      final document = fixture.fixture();
      final anchor = VideoDrawingAnchor.capture(
        document,
        fixture.ms(40),
        targetId: 'target',
      );
      final stroke = DrawingStroke(
        tool: DrawingTool.ellipse,
        style: const DrawingStyle(),
        points: const [Offset(140, 270), Offset(310, 310)],
      );
      final displayed = DrawingGeometry.graphic(stroke, name: 'ring');
      final next = VideoAnnotationEdits.addStroke(
        document: document,
        anchor: anchor,
        stroke: stroke,
        name: 'ring',
        timing: AnnotationTiming(
          start: fixture.ms(40),
          drawDuration: fixture.ms(400),
        ),
      );
      final added = next.annotations.last;
      final center = anchor.transform.map(
        added.graphic.rect.center.dx,
        added.graphic.rect.center.dy,
      );
      expect(center.x, closeTo(displayed.rect.center.dx, 1e-8));
      expect(center.y, closeTo(displayed.rect.center.dy, 1e-8));
      expect(added.graphic.width * 1.2, closeTo(displayed.width, 1e-8));
      expect(added.graphic.svg, displayed.svg);
      expect(next.annotations.first, same(document.annotations.first));
      expect(next.targets, same(document.targets));
      final cubit = VideoDocumentCubit(document);
      expect(cubit.commit(next), isTrue);
      cubit.undo();
      expect(cubit.state.document, same(document));
      cubit.redo();
      expect(cubit.state.document, same(next));
      await cubit.close();
    },
  );
  test('rotation preserves full preset shape; missing, stale and skewed targets reject drawing', () {
    final original = fixture.fixture();
    final target = original.targets.single;
    final transform = FrameTransform(0, -2, 600, 2, 0, 50);
    final document = original.copyWith(
      targets: [
        target.withPath(
          TrackingPath(
            identity: target.identity,
            samples: [
              TrackingSample(
                presentationTime: fixture.ms(40),
                status: TrackingStatus.valid,
                transform: transform,
              ),
            ],
          ),
        ),
      ],
    );
    final anchor = VideoDrawingAnchor.capture(
      document,
      fixture.ms(40),
      targetId: 'target',
    );
    final stroke = DrawingStroke(
      tool: DrawingTool.rectangle,
      style: const DrawingStyle(),
      points: const [Offset(150, 200), Offset(300, 320)],
    );
    final next = VideoAnnotationEdits.addStroke(
      document: document,
      anchor: anchor,
      stroke: stroke,
      name: 'rectangle',
      timing: AnnotationTiming(
        start: fixture.ms(40),
        drawDuration: fixture.ms(400),
      ),
    );
    expect(
      next.annotations.last.graphic.rotation,
      closeTo(-1.5707963267948966, 1e-12),
    );
    expect(() => anchor.validate(original), throwsStateError);
    expect(
      () => VideoDrawingAnchor.capture(
        original,
        fixture.ms(90),
        targetId: 'target',
      ),
      throwsStateError,
    );
    expect(
      () => VideoDrawingAnchor.capture(original, fixture.ms(41)),
      throwsArgumentError,
    );
    final skewed = document.copyWith(
      targets: [
        target.withPath(
          TrackingPath(
            identity: target.identity,
            samples: [
              TrackingSample(
                presentationTime: fixture.ms(40),
                status: TrackingStatus.valid,
                transform: FrameTransform(1, .3, 0, 0, 1, 0),
              ),
            ],
          ),
        ),
      ],
    );
    expect(
      () => VideoAnnotationEdits.addStroke(
        document: skewed,
        anchor: VideoDrawingAnchor.capture(
          skewed,
          fixture.ms(40),
          targetId: 'target',
        ),
        stroke: stroke,
        name: 'rectangle',
        timing: next.annotations.last.timing,
      ),
      throwsUnsupportedError,
    );
    final point = transform.inverse.map(300, 210);
    final restored = transform.map(point.x, point.y);
    expect(restored.x, closeTo(300, 1e-10));
    expect(restored.y, closeTo(210, 1e-10));
  });
}
