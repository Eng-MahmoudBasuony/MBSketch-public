import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/features/video_annotation/application/video_drawing_audio_windows.dart';
import 'package:mbsketch/features/video_annotation/application/video_ink_plan.dart';
import 'package:mbsketch/features/video_annotation/domain/video_annotation_document.dart';
import 'package:mbsketch/features/video_annotation/domain/annotation_timing.dart';
import 'package:mbsketch/features/video_annotation/domain/tracking_path.dart';
import 'package:mbsketch/features/video_annotation/domain/frame_transform.dart';

import 'video_ink_plan_test.dart' as fixtures;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('held VFR activity excludes lost and unanalysed targets', () async {
    final store = ArtworkStore();
    addTearDown(store.dispose);
    final ink = await VideoInkPlan.prepare(fixtures.fixture(), store);
    final preparedAudio = PreparedVideoDrawingAudio.prepare(ink);
    final changedAudio = await VideoInkPlan.prepare(
      ink.document.copyWith(originalAudioVolume: .5),
      store,
      previous: ink,
    );
    final retained = PreparedVideoDrawingAudio.prepare(
      changedAudio,
      previous: preparedAudio,
    );
    expect(retained.windows, same(preparedAudio.windows));
    expect(() => retained.windows.add((1, 2)), throwsUnsupportedError);
    final target = ink.document.targets.single;
    final corrected = await VideoInkPlan.prepare(
      ink.document.copyWith(
        targets: [
          target.withPath(
            target.path!.withManualSample(
              TrackingSample(
                presentationTime: const Duration(milliseconds: 90),
                status: TrackingStatus.valid,
                origin: TrackingSampleOrigin.manual,
                transform: FrameTransform.identity,
              ),
            ),
          ),
        ],
      ),
      store,
      previous: ink,
    );
    final changedTracking = PreparedVideoDrawingAudio.prepare(
      corrected,
      previous: retained,
    );
    expect(changedTracking.windows, [(.04, .54)]);
    expect(changedTracking.windows, isNot(same(retained.windows)));
    expect(videoDrawingAudioWindows(ink), [(.04, .09)]);
    final interval = DoodleRenderer.drawingInterval(
      ink.coordinates.settings,
      ink.ink.single.plan,
    )!;
    expect(interval.start, .04);
    expect(interval.end, .54);
    // The ordinary vector interval agrees with actual shared-renderer poses.
    for (final time in [.03, .29, .54]) {
      final recorder = PictureRecorder();
      final pose = DoodleRenderer(store).paintInk(
        Canvas(recorder),
        ink.coordinates.settings,
        ink.ink.single.paintPlans,
        time,
        showHand: false,
      );
      recorder.endRecording().dispose();
      expect(pose != null, time == .29);
    }
  });
  test(
    'overlapping activity merges once; hidden and pop-in ink stays silent',
    () async {
      final store = ArtworkStore();
      addTearDown(store.dispose);
      final original = fixtures.fixture();
      final example = original.annotations.single;
      VideoAnnotation mark(String id, int start, {bool visible = true}) =>
          VideoAnnotation(
            graphic: example.graphic.copyWith(id: id, visible: visible),
            timing: AnnotationTiming(
              start: Duration(milliseconds: start),
              drawDuration: const Duration(milliseconds: 500),
            ),
          );
      final document = original.copyWith(
        annotations: [
          mark('first', 0),
          mark('second', 250),
          mark('hidden', 900, visible: false),
        ],
      );
      final ink = await VideoInkPlan.prepare(document, store);
      expect(videoDrawingAudioWindows(ink), [(0.0, .75)]);
      final pop = await VideoInkPlan.prepare(
        document.copyWith(
          drawingSettings: document.drawingSettings.copyWith(
            entrance: Entrance.popIn,
          ),
        ),
        store,
        previous: ink,
      );
      expect(videoDrawingAudioWindows(pop), isEmpty);
      expect(document.annotations.length, 3);
      expect(document.annotations.last.graphic.visible, isFalse);
    },
  );
}
