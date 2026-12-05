import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/scene_audio/domain/audio_clip_draft.dart';
import 'package:mbsketch/features/scene_audio/presentation/audio_editor/audio_clip_draft_cubit.dart';

void main() {
  const backup = AudioClip(name: 'original.wav', data: 'original');
  const source = AudioClip(
    name: 'processed.wav',
    data: 'processed',
    beforeLeveling: backup,
    trimStart: 2,
    trimEnd: 8,
    volume: .35,
  );
  test('unchanged project music draft retains the source identity', () {
    expect(AudioClipDraft.fromClip(source).toClip(), same(source));
  });
  test('draft updates remain temporary and preserve source audio and leveling backup', () async {
    final cubit = AudioClipDraftCubit(source);
    addTearDown(cubit.close);
    cubit.setStart(3);
    cubit.setEnd(0);
    cubit.setVolume(.5);
    cubit.setDrawingOnly(true);
    final edited = cubit.state.toClip();
    expect(edited.data, source.data);
    expect(edited.name, source.name);
    expect(edited.beforeLeveling, same(backup));
    expect(edited.trimStart, 3);
    expect(edited.trimEnd, 0);
    expect(edited.volume, .5);
    expect(edited.drawingOnly, true);
    expect(source.trimStart, 2);
    expect(source.volume, .35);
    expect(source.drawingOnly, false);
  });
  test(
    'invalid range cannot apply while removal does not require valid trim',
    () {
      final invalid = AudioClipDraft.fromClip(source)
          .copyWith(start: 8, end: 8);
      expect(invalid.canApply, false);
      expect(invalid.toClip, throwsFormatException);
      expect(AudioClipEdit(AudioClipEditAction.remove, invalid).clip, isNull);
      expect(
        AudioClipDraft.fromClip(source).copyWith(start: -1).canApply,
        false,
      );
    },
  );
}
