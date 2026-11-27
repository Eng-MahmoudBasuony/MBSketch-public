import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/video_annotation/application/video_document_cubit.dart';
import 'package:mbsketch/features/video_annotation/application/video_target_draft.dart';
import 'package:mbsketch/features/video_annotation/domain/frame_transform.dart';
import 'package:mbsketch/features/video_annotation/domain/tracking_path.dart';
import 'package:mbsketch/features/video_annotation/domain/tracking_region.dart';
import 'package:mbsketch/features/video_annotation/domain/video_annotation_document.dart';

import 'video_document_test.dart' as fixture;

VideoAnnotationDocument untrackedDocument() {
  final original = fixture.document();
  return original.copyWith(
    annotations: [
      VideoAnnotation(
        graphic: original.annotations.single.graphic,
        timing: original.annotations.single.timing,
      ),
    ],
  );
}

void main() {
  test(
    'target preview links once; apply retains unrelated edits with one Undo',
    () async {
      final original = untrackedDocument();
      final owner = VideoDocumentCubit(original);
      addTearDown(owner.close);
      final draft = VideoTargetDraft(
        document: original,
        targetId: 'new-target',
        displayedFrame: Duration.zero,
        region: TrackingRegion(20, 20, 30, 20),
        viewport: TrackingRegion(0, 0, 100, 100),
        annotationId: 'graphic',
      );
      final path = TrackingPath(
        identity: draft.target.identity,
        samples: [
          TrackingSample(
            presentationTime: Duration.zero,
            status: TrackingStatus.valid,
            transform: FrameTransform.identity,
          ),
        ],
      );
      final preview = draft.preview(original, path);
      expect(owner.state.document, same(original));
      expect(preview.annotations.single.targetId, 'new-target');
      expect(
        preview.annotations.single.timing,
        same(original.annotations.single.timing),
      );
      expect(
        preview.annotations.single.graphic.id,
        original.annotations.single.graphic.id,
      );
      owner.commit(original.copyWith(title: 'edited meanwhile'));
      final beforeApply = owner.state.document;
      owner.commit(draft.preview(beforeApply, path));
      expect(owner.state.document.title, 'edited meanwhile');
      expect(owner.state.document.targets.length, 2);
      expect(() => draft.preview(owner.state.document, path), throwsStateError);
      owner.undo();
      expect(owner.state.document, same(beforeApply));
      owner.redo();
      expect(owner.state.document.annotations.single.targetId, 'new-target');
    },
  );
  test('invalid ROI, stale source, edited link and lost anchor fail without mutation', () {
    final original = untrackedDocument();
    VideoTargetDraft capture({String? annotationId}) => VideoTargetDraft(
      document: original,
      targetId: 'new-target',
      displayedFrame: Duration.zero,
      region: TrackingRegion(20, 20, 30, 20),
      viewport: TrackingRegion(0, 0, 100, 100),
      annotationId: annotationId,
    );
    final draft = capture(annotationId: 'graphic');
    expect(
      () => VideoTargetDraft(
        document: fixture.document(),
        targetId: 'new-target',
        displayedFrame: Duration.zero,
        region: TrackingRegion(20, 20, 30, 20),
        viewport: TrackingRegion(0, 0, 100, 100),
        annotationId: 'graphic',
      ),
      throwsUnsupportedError,
    );
    final path = TrackingPath(
      identity: draft.target.identity,
      samples: [
        TrackingSample(
          presentationTime: Duration.zero,
          status: TrackingStatus.valid,
          transform: FrameTransform.identity,
        ),
      ],
    );
    expect(
      () => VideoTargetDraft(
        document: original,
        targetId: 'new-target',
        displayedFrame: fixture.us(2),
        region: TrackingRegion(20, 20, 30, 20),
        viewport: TrackingRegion(0, 0, 100, 100),
      ),
      throwsArgumentError,
    );
    expect(
      () => VideoTargetDraft(
        document: original,
        targetId: 'new-target',
        displayedFrame: Duration.zero,
        region: TrackingRegion(90, 20, 30, 20),
        viewport: TrackingRegion(0, 0, 100, 100),
      ),
      throwsArgumentError,
    );
    expect(
      () => draft.preview(original.copyWith(source: fixture.source()), path),
      throwsStateError,
    );
    expect(
      () => draft.preview(original.copyWith(annotations: []), path),
      throwsStateError,
    );
    expect(
      () => draft.preview(
        original,
        TrackingPath(
          identity: draft.target.identity,
          samples: [
            TrackingSample(
              presentationTime: Duration.zero,
              status: TrackingStatus.lost,
            ),
          ],
        ),
      ),
      throwsStateError,
    );
    expect(original.annotations.single.targetId, isNull);
    expect(
      () => draft.preview(
        original,
        TrackingPath(
          identity: draft.target.identity,
          samples: [
            TrackingSample(
              presentationTime: Duration.zero,
              status: TrackingStatus.valid,
              transform: FrameTransform(1, 0, 5, 0, 1, 2),
            ),
          ],
        ),
      ),
      throwsStateError,
    );
    expect(original.targets.length, 1);
  });
}
