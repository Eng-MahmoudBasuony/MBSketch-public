import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/video_annotation/domain/audio/video_audio_plan.dart';
import 'package:mbsketch/features/video_annotation/domain/audio/video_audio_edits.dart';
import 'package:mbsketch/features/video_annotation/domain/sessions/video_document_cubit.dart';
import 'package:mbsketch/features/video_annotation/domain/video_annotation_document.dart';

import 'video_audio_plan_test.dart' as fixture;

void main() {
  test('drawing sound overlaps narration as a separate lane without weakening voice validation', () {
    final base = fixture.fixture(), voice = fixture.fixture().audio.first;
    VideoAudioPlacement pencil(String id, {bool gated = true}) =>
        VideoAudioPlacement(
          id: id,
          start: voice.start,
          sourceDuration: voice.sourceDuration,
          clip: AudioClip(
            name: 'pencil',
            data: voice.clip.data,
            trimStart: 1,
            trimEnd: 3,
            drawingOnly: gated,
          ),
        );
    final mixed = VideoAudioEdits.add(base, pencil('pencil'));
    expect(mixed.audio.length, 3);
    final plan = VideoAudioPlan.prepare(mixed, drawingWindows: [(2.0, 3.0)]);
    expect(
      plan.inputs.last.region.mixGroup,
      isNot(plan.inputs[1].region.mixGroup),
    );
    expect(mixed.annotations, same(base.annotations));
    expect(
      () =>
          VideoAudioEdits.add(base, pencil('overlapping-voice', gated: false)),
      throwsArgumentError,
    );
    expect(
      () => VideoAudioEdits.add(mixed, pencil('overlapping-pencil')),
      throwsArgumentError,
    );
    expect(
      VideoAudioEdits.validationError(base, [voice, pencil(voice.id)]),
      'Invalid audio timing.',
    );
  });
  test(
    'audio intents preserve source/artwork/tracking and one committed Undo',
    () async {
      final original = fixture.fixture();
      final owner = VideoDocumentCubit(original);
      final muted = VideoAudioEdits.originalVolume(original, 0);
      expect(muted.annotations, same(original.annotations));
      expect(muted.targets, same(original.targets));
      expect(muted.audio, same(original.audio));
      expect(muted.source, same(original.source));
      expect(VideoAudioEdits.originalVolume(muted, 0), same(muted));
      expect(owner.commit(muted), isTrue);
      owner.undo();
      expect(owner.state.document, same(original));
      owner.redo();
      expect(owner.state.document, same(muted));
      final first = original.audio.first;
      final moved = VideoAudioPlacement(
        id: first.id,
        clip: first.clip,
        start: const Duration(seconds: 1),
        sourceDuration: first.sourceDuration,
      );
      final replaced = VideoAudioEdits.replace(muted, moved);
      expect(replaced.audio.first, same(moved));
      expect(replaced.audio.last, same(original.audio.last));
      expect(VideoAudioEdits.replace(replaced, moved), same(replaced));
      final removed = VideoAudioEdits.remove(replaced, moved.id);
      expect(removed.audio.single, same(original.audio.last));
      expect(VideoAudioEdits.remove(removed, moved.id), same(removed));
      final added = VideoAudioEdits.add(removed, moved);
      expect(added.audio, [original.audio.last, moved]);
      expect(added.originalAudioVolume, 0);
      await owner.close();
    },
  );

  test(
    'invalid gain, duplicate/missing identities and overflow never mutate',
    () {
      final document = fixture.fixture();
      for (final gain in [double.nan, double.infinity, -.01, 1.01]) {
        expect(
          () => VideoAudioEdits.originalVolume(document, gain),
          throwsArgumentError,
        );
      }
      expect(
        () => VideoAudioEdits.add(document, document.audio.first),
        throwsStateError,
      );
      final overflowing = VideoAudioPlacement(
        id: document.audio.first.id,
        clip: document.audio.first.clip,
        start: const Duration(seconds: 9),
        sourceDuration: document.audio.first.sourceDuration,
      );
      expect(
        () => VideoAudioEdits.replace(document, overflowing),
        throwsArgumentError,
      );
      final missing = VideoAudioPlacement(
        id: 'missing',
        clip: overflowing.clip,
        start: Duration.zero,
        sourceDuration: overflowing.sourceDuration,
      );
      expect(
        () => VideoAudioEdits.replace(document, missing),
        throwsStateError,
      );
      expect(document.originalAudioVolume, .5);
      expect(document.audio.length, 2);
    },
  );
  test('added narration uses the existing non-overlap lane contract', () {
    final document = fixture.fixture();
    final clip = document.audio.first;
    final overlap = VideoAudioPlacement(
      id: 'overlap',
      clip: clip.clip,
      start: const Duration(seconds: 3),
      sourceDuration: clip.sourceDuration,
    );
    expect(() => VideoAudioEdits.add(document, overlap), throwsArgumentError);
    final touching = VideoAudioPlacement(
      id: overlap.id,
      clip: overlap.clip,
      start: const Duration(seconds: 7),
      sourceDuration: overlap.sourceDuration,
    );
    final added = VideoAudioEdits.add(document, touching);
    expect(added.audio.last, same(touching));
    expect(document.audio.length, 2);
    expect(added.originalAudioVolume, document.originalAudioVolume);
  });
}
