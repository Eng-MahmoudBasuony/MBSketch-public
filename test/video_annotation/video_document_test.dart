import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/graphic.dart';
import 'package:mbsketch/core/document/domain/project.dart' show AudioClip;
import 'package:mbsketch/features/video_annotation/domain/sessions/video_document_cubit.dart';
import 'package:mbsketch/features/video_annotation/domain/annotation_timing.dart';
import 'package:mbsketch/features/video_annotation/domain/frame_transform.dart';
import 'package:mbsketch/features/video_annotation/domain/tracking_path.dart';
import 'package:mbsketch/features/video_annotation/domain/tracking_region.dart';
import 'package:mbsketch/features/video_annotation/domain/video_annotation_document.dart';
import 'package:mbsketch/features/video_annotation/domain/video_source.dart';
import 'package:mbsketch/features/video_annotation/domain/video_tracking_target.dart';

Duration us(int value) => Duration(microseconds: value);
VideoSource source({String fingerprint = 'source-a'}) => VideoSource(
  path: '/video.mov',
  fingerprint: fingerprint,
  width: 100,
  height: 100,
  duration: us(100000),
  frameTimes: [us(0), us(13000), us(41000), us(75000)],
);
final targetIdentity = TrackingIdentity(
  videoFingerprint: 'source-a',
  targetId: 'target',
  targetRevision: 0,
);
TrackingSample sample(int time, {bool manual = false}) => TrackingSample(
  presentationTime: us(time),
  status: TrackingStatus.valid,
  transform: manual
      ? FrameTransform(1, 0, 5, 0, 1, 7)
      : FrameTransform.identity,
  origin: manual ? TrackingSampleOrigin.manual : TrackingSampleOrigin.analysis,
);
VideoTrackingTarget target({TrackingPath? path}) => VideoTrackingTarget(
  identity: targetIdentity,
  anchorTime: us(0),
  region: TrackingRegion(10, 10, 20, 20),
  viewport: TrackingRegion(0, 0, 100, 100),
  path: path,
);
VideoAnnotationDocument document() => VideoAnnotationDocument(
  id: 'document',
  title: 'شرح / explanation',
  source: source(),
  targets: [target()],
  annotations: [
    VideoAnnotation(
      graphic: Graphic(id: 'graphic', text: 'Hosted مستضاف'),
      timing: AnnotationTiming(start: us(0), drawDuration: us(13000)),
      targetId: 'target',
    ),
  ],
);
void main() {
  test(
    'annotation freezes mutable metadata without replacing approved payloads',
    () {
      final metadata = <String, dynamic>{
        'nested': <String, dynamic>{
          'values': [1, 2],
        },
      };
      final graphic = Graphic(
        id: 'annotation',
        svg: '<svg/>',
        fontData: 'approved-font',
        sourceJson: metadata,
      );
      final annotation = VideoAnnotation(
        graphic: graphic,
        timing: AnnotationTiming(start: us(0), drawDuration: us(10)),
      );
      (metadata['nested'] as Map)['values'] = <int>[];
      expect(annotation.graphic.sourceJson['nested'], {
        'values': [1, 2],
      });
      expect(annotation.graphic.id, graphic.id);
      expect(annotation.graphic.svg, graphic.svg);
      expect(annotation.graphic.fontData, graphic.fontData);
      expect(
        () => (annotation.graphic.sourceJson['nested'] as Map).clear(),
        throwsUnsupportedError,
      );
      expect(
        () => VideoAnnotation(
          graphic: Graphic(id: 'bad', width: double.nan),
          timing: AnnotationTiming(start: us(0), drawDuration: us(10)),
        ),
        throwsArgumentError,
      );
    },
  );
  test('precise 30fps media times survive document persistence and reject mismatches', () {
    final video = VideoSource(
      path: '/30fps.mp4',
      fingerprint: 'video',
      width: 100,
      height: 100,
      duration: us(100000),
      frameTimes: [us(0), us(33333), us(66667)],
      frameTicks: [
        SourceFrameTime(0, 30),
        SourceFrameTime(1, 30),
        SourceFrameTime(2, 30),
      ],
    );
    expect(video.frameTicks[1].value, 1);
    expect(video.frameTicks[1].timescale, 30);
    expect(video.frameTicks[1].microseconds, 33333);
    expect(
      SourceFrameTime(10000000000000, 1000000000).microseconds,
      10000000000,
    );
    expect(() => SourceFrameTime(1, 0), throwsArgumentError);
    expect(
      () => VideoSource(
        path: '/bad',
        fingerprint: 'video',
        width: 100,
        height: 100,
        duration: us(100000),
        frameTimes: [us(0), us(33333)],
        frameTicks: [SourceFrameTime(0, 30), SourceFrameTime(2, 30)],
      ),
      throwsArgumentError,
    );
  });
  test('video source uses original VFR timestamps with immutable data', () {
    final video = source();
    expect(video.frameAt(us(40000)), us(13000));
    expect(video.frameAt(us(75000)), us(75000));
    expect(video.frameAt(us(0)), us(0));
    expect(video.frameAt(us(13000)), us(13000));
    expect(video.frameAt(us(999999)), us(75000));
    expect(() => video.frameTimes.clear(), throwsUnsupportedError);
    expect(
      () => VideoSource(
        path: 'x',
        fingerprint: 'a',
        width: 10,
        height: 10,
        duration: us(3),
        frameTimes: [us(1)],
      ),
      throwsArgumentError,
    );
  });
  test(
    'independent history preserves assets, no-op, redo and identity',
    () async {
      final before = document();
      final cubit = VideoDocumentCubit(before);
      addTearDown(cubit.close);
      expect(cubit.commit(before.copyWith()), isFalse);
      expect(cubit.state.canUndo, isFalse);
      final audioOnly = before.copyWith(originalAudioVolume: .3);
      expect(audioOnly.annotations, same(before.annotations));
      expect(audioOnly.targets, same(before.targets));
      expect(audioOnly.source, same(before.source));
      cubit.commit(before.copyWith(title: 'new'));
      expect(
        cubit.state.document.annotations.single.graphic,
        same(before.annotations.single.graphic),
      );
      cubit.undo();
      expect(cubit.state.document, same(before));
      cubit.redo();
      expect(cubit.state.document.title, 'new');
      cubit.undo();
      cubit.commit(before.copyWith(originalAudioVolume: 0));
      expect(cubit.state.canRedo, isFalse);
      expect(
        () => cubit.commit(
          VideoAnnotationDocument(id: 'other', title: '', source: source()),
        ),
        throwsArgumentError,
      );
    },
  );
  test('analysis apply preserves intervening audio and manual corrections in one Undo', () async {
    final cubit = VideoDocumentCubit(document());
    addTearDown(cubit.close);
    final manual = sample(41000, manual: true);
    final corrected = TrackingPath(identity: targetIdentity, samples: [manual]);
    cubit.commit(
      cubit.state.document.copyWith(
        targets: [target(path: corrected)],
        originalAudioVolume: .4,
      ),
    );
    final beforeApply = cubit.state.document;
    final result = TrackingPath(
      identity: targetIdentity,
      samples: [sample(0), sample(41000), sample(75000)],
    );
    cubit.applyTracking(result);
    expect(cubit.state.document.originalAudioVolume, .4);
    expect(cubit.state.document.targets.single.path!.samples[1], same(manual));
    cubit.undo();
    expect(cubit.state.document, same(beforeApply));
    cubit.redo();
    expect(cubit.state.document.targets.single.path!.samples[1], same(manual));
    final stale = TrackingPath(
      identity: TrackingIdentity(
        videoFingerprint: 'source-a',
        targetId: 'target',
        targetRevision: 1,
      ),
      samples: [],
    );
    expect(() => cubit.applyTracking(stale), throwsStateError);
    cubit.commit(
      cubit.state.document.copyWith(source: source(fingerprint: 'new-video')),
    );
    expect(cubit.state.document.incompatibleTargets, hasLength(1));
    expect(() => cubit.applyTracking(result), throwsStateError);
  });
  test(
    'invalid targets and non-frame samples rejected; overflow remains explicit',
    () {
      expect(
        () => document().copyWith(
          targets: [
            target(
              path: TrackingPath(
                identity: targetIdentity,
                samples: [sample(33333)],
              ),
            ),
          ],
        ),
        throwsArgumentError,
      );
      expect(
        () => document().copyWith(
          annotations: [
            document().annotations.single,
            document().annotations.single,
          ],
        ),
        throwsArgumentError,
      );
      final clip = const AudioClip(
        name: 'audio',
        data: 'payload',
        trimStart: .01,
        trimEnd: .09,
      );
      final audio = VideoAudioPlacement(
        id: 'audio',
        clip: clip,
        start: us(75000),
        sourceDuration: us(100000),
      );
      final changed = document().copyWith(
        audio: [audio],
        annotations: [
          VideoAnnotation(
            graphic: Graphic(id: 'overflow'),
            timing: AnnotationTiming(start: us(75000), drawDuration: us(50000)),
          ),
        ],
      );
      expect(changed.audioOverflows, [audio]);
      expect(
        changed.annotationConflicts.single.kind,
        AnnotationConflictKind.exceedsVideo,
      );
      expect(changed.source.duration, us(100000));
      expect(audio.duration, us(80000));
      expect(
        () => VideoAudioPlacement(
          id: 'bad',
          clip: const AudioClip(name: 'a', data: '', volume: double.nan),
          start: us(0),
          sourceDuration: us(100),
        ),
        throwsArgumentError,
      );
    },
  );
}
