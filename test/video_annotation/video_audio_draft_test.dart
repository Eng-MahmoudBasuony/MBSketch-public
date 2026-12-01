import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/media/application/audio_file_reader.dart';
import 'package:mbsketch/core/media/application/waveform_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/waveform.dart';
import 'package:mbsketch/features/video_annotation/presentation/audio_editor/video_audio_draft_cubit.dart';
import 'package:mbsketch/features/video_annotation/application/video_document_cubit.dart';

import 'video_audio_plan_test.dart' as fixture;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('volume and trim remain draft-only and apply once retaining unrelated edits', () async {
    final source = fixture.fixture();
    final owner = VideoDocumentCubit(source);
    final draft = VideoAudioDraftCubit(
      owner: owner,
      reader: AudioFileReader(WaveformRepository()),
    );
    draft.volume(.2);
    final first = source.audio.first;
    draft.edit(first.id, first.clip, const Duration(seconds: 1));
    expect(owner.state.document, same(source));
    owner.commit(source.copyWith(title: 'changed elsewhere'));
    expect(draft.apply(), isTrue);
    final applied = owner.state.document;
    expect(applied.title, 'changed elsewhere');
    expect(applied.originalAudioVolume, .2);
    expect(applied.audio.first.start, const Duration(seconds: 1));
    expect(applied.annotations, same(source.annotations));
    expect(applied.targets, same(source.targets));
    owner.undo();
    expect(owner.state.document.audio, same(source.audio));
    owner.redo();
    expect(owner.state.document, same(applied));
    await draft.close();
    expect(owner.isClosed, isFalse);
    await owner.close();
  });

  test('reset is a no-op and stale audio/source edits are rejected', () async {
    final owner = VideoDocumentCubit(fixture.fixture());
    final draft = VideoAudioDraftCubit(
      owner: owner,
      reader: AudioFileReader(WaveformRepository()),
    );
    final first = owner.state.document.audio.first;
    draft.volume(.1);
    draft.volume(.5);
    draft.edit(
      first.id,
      AudioClip(
        name: first.clip.name,
        data: first.clip.data,
        trimStart: first.clip.trimStart,
        trimEnd: first.clip.trimEnd,
        volume: first.clip.volume,
      ),
      first.start,
    );
    expect(draft.apply(), isFalse);
    expect(owner.state.revision, 0);
    owner.commit(owner.state.document.copyWith(originalAudioVolume: .7));
    expect(draft.apply, throwsStateError);
    await draft.close();
    await owner.close();
  });

  test(
    'overlong imports stay editable; trim clears conflict before one apply',
    () async {
      final owner = VideoDocumentCubit(fixture.fixture().copyWith(audio: []));
      final waveforms = WaveformRepository(
        decode: (_) async => Waveform([.2], 12),
      );
      final draft = VideoAudioDraftCubit(
        owner: owner,
        reader: AudioFileReader(waveforms),
      );
      await draft.importAudio(
        SceneAudioFile('voice.wav', () async => Uint8List.fromList([1, 2, 3])),
        Duration.zero,
      );
      expect(
        draft.state.audio.single.sourceDuration,
        const Duration(seconds: 12),
      );
      expect(draft.state.error, 'Audio extends beyond the source video.');
      expect(draft.apply, throwsStateError);
      expect(owner.state.revision, 0);
      final imported = draft.state.audio.single;
      draft.edit(
        imported.id,
        AudioClip(
          name: imported.clip.name,
          data: imported.clip.data,
          trimEnd: 8,
        ),
        Duration.zero,
      );
      expect(draft.state.error, isNull);
      expect(draft.apply(), isTrue);
      expect(
        owner.state.document.audio.single.duration,
        const Duration(seconds: 8),
      );
      await draft.close();
      await owner.close();
    },
  );

  test(
    'closing during import rejects late bytes without touching the owner',
    () async {
      final owner = VideoDocumentCubit(fixture.fixture());
      final bytes = Completer<Uint8List>();
      var decoded = false;
      final reader = AudioFileReader(
        WaveformRepository(
          decode: (_) async {
            decoded = true;
            return Waveform([.1], 2);
          },
        ),
      );
      final draft = VideoAudioDraftCubit(owner: owner, reader: reader);
      final pending = draft.importAudio(
        SceneAudioFile('late.wav', () => bytes.future),
        const Duration(seconds: 7),
      );
      expect(draft.state.busy, isTrue);
      await draft.close();
      bytes.complete(Uint8List.fromList([1]));
      await pending;
      expect(decoded, isFalse);
      expect(owner.state.revision, 0);
      expect(owner.isClosed, isFalse);
      await owner.close();
    },
  );
}
