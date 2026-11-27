import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/video_annotation/application/video_document_cubit.dart';
import 'package:mbsketch/features/video_annotation/application/video_target_draft.dart';
import 'package:mbsketch/features/video_annotation/domain/tracking_region.dart';
import 'package:mbsketch/features/video_annotation/domain/tracking_path.dart';
import 'package:mbsketch/features/video_annotation/domain/video_annotation_document.dart';
import 'package:mbsketch/features/video_annotation/infrastructure/native_tracking_review_factory.dart';
import 'package:mbsketch/features/video_annotation/infrastructure/native_video_inspector.dart';
import 'package:mbsketch/features/video_annotation/infrastructure/video_document_codec.dart';

void main() {
  test(
    'verified native review uses actual helpers and source PTS; preview/apply remain separate',
    () async {
      final root = Directory.current.path;
      final inspector = NativeVideoInspector(
        executablePath:
            '$root/artifacts/video-annotation/native-proof-package-05/video-source-inspector',
      );
      final source = await inspector
          .inspect('$root/artifacts/video-annotation/browser-scroll-01.mov')
          .result;
      final owner = VideoDocumentCubit(
        VideoAnnotationDocument(
          id: 'native-review',
          title: 'verified source',
          source: source,
        ),
      );
      final factory = NativeTrackingReviewFactory(
        executable:
            '$root/artifacts/video-annotation/native-proof-package-05/video-tracking-worker',
        inspector: inspector,
      );
      final draft = VideoTargetDraft(
        document: owner.state.document,
        targetId: 'native-target',
        displayedFrame: Duration.zero,
        region: TrackingRegion(160, 593, 730, 35),
        viewport: TrackingRegion(0, 85, 1182, 875),
      );
      final review = factory.newTarget(owner, draft);
      addTearDown(() async {
        await review.close();
        await owner.close();
      });
      await review.analyze(Duration.zero, const Duration(seconds: 3));
      final path = review.analysis.state.path!;
      expect(
        path.samples.length,
        source.frameTimes
            .where((time) => time < const Duration(seconds: 3))
            .length,
      );
      expect(path.validSampleCount, path.samples.length);
      expect(owner.state.revision, 0);
      expect(review.preview().targets.single.path, same(path));
      expect(owner.state.document.targets, isEmpty);
      expect(review.apply(), isTrue);
      expect(owner.state.revision, 1);
      owner.undo();
      expect(owner.state.document.targets, isEmpty);
      expect(owner.state.document.source, same(source));
    },
    skip:
        !const bool.fromEnvironment('VIDEO_NATIVE_TRACKING') ||
        !Platform.isMacOS,
    timeout: const Timeout(Duration(minutes: 2)),
  );
  test(
    'real partial reanalysis retains manual correction, unrelated frames and persisted history',
    () async {
      final root = Directory.current.path;
      final inspector = NativeVideoInspector(
        executablePath:
            '$root/artifacts/video-annotation/native-proof-package-05/video-source-inspector',
      );
      final source = await inspector
          .inspect('$root/artifacts/video-annotation/browser-scroll-01.mov')
          .result;
      final owner = VideoDocumentCubit(
        VideoAnnotationDocument(
          id: 'native-partial-review',
          title: 'verified source',
          source: source,
        ),
      );
      final factory = NativeTrackingReviewFactory(
        executable:
            '$root/artifacts/video-annotation/native-proof-package-05/video-tracking-worker',
        inspector: inspector,
      );
      final initial = factory.newTarget(
        owner,
        VideoTargetDraft(
          document: owner.state.document,
          targetId: 'native-target',
          displayedFrame: Duration.zero,
          region: TrackingRegion(160, 593, 730, 35),
          viewport: TrackingRegion(0, 85, 1182, 875),
        ),
      );
      addTearDown(() async {
        await initial.close();
        await owner.close();
      });
      await initial.analyze(Duration.zero, const Duration(seconds: 3));
      expect(initial.apply(), isTrue);
      await initial.close();
      final previousPath = owner.state.document.targets.single.path!;
      final review = factory.existingTarget(owner, 'native-target');
      addTearDown(review.close);
      final start = source.frameAt(const Duration(seconds: 1));
      const end = Duration(seconds: 2);
      final observed = previousPath.sampleAtFrame(start)!;
      final correction = TrackingSample(
        presentationTime: start,
        status: observed.status,
        transform: observed.transform,
        origin: TrackingSampleOrigin.manual,
      );
      review.correct(correction);
      await review.analyze(start, end);
      // The real worker starts from corrected geometry. Reanalysis must not
      // replace that manual point or touch frames outside its requested range.
      final previewPath = review.preview().targets.single.path!;
      expect(previewPath.sampleAtFrame(start), same(correction));
      for (final sample in previousPath.samples) {
        if (sample.presentationTime < start || sample.presentationTime >= end) {
          expect(
            previewPath.sampleAtFrame(sample.presentationTime),
            same(sample),
          );
        }
      }
      expect(owner.state.revision, 1);
      owner.commit(owner.state.document.copyWith(title: 'concurrent title'));
      final beforeApply = owner.state.document;
      expect(review.apply(), isTrue);
      final committed = owner.state.document;
      expect(committed.title, 'concurrent title');
      owner.undo();
      expect(owner.state.document, same(beforeApply));
      owner.redo();
      expect(owner.state.document, same(committed));
      final codec = VideoDocumentCodec();
      final reopened = codec
          .decode(codec.encode(VideoDocumentFile(committed)))
          .document;
      final reopenedPath = reopened.targets.single.path!;
      expect(reopenedPath.samples.length, previousPath.samples.length);
      expect(
        reopenedPath.sampleAtFrame(start)!.origin,
        TrackingSampleOrigin.manual,
      );
      for (final sample in committed.targets.single.path!.samples) {
        final restored = reopenedPath.sampleAtFrame(sample.presentationTime)!;
        expect(restored.status, sample.status);
        expect(restored.origin, sample.origin);
        expect(restored.transform, sample.transform);
      }
    },
    skip:
        !const bool.fromEnvironment('VIDEO_NATIVE_TRACKING') ||
        !Platform.isMacOS,
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
