import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/media/application/audio_file_reader.dart';
import 'package:mbsketch/core/media/application/waveform_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/audio_leveling/application/audio_leveling_draft_cubit.dart';
import 'package:mbsketch/features/audio_leveling/application/editor_narration_leveling_document.dart';
import 'package:mbsketch/features/audio_leveling/application/narration_leveling_document.dart';
import 'package:mbsketch/features/audio_leveling/domain/audio_leveling.dart';
import 'package:mbsketch/features/video_annotation/presentation/audio_editor/video_audio_draft_cubit.dart';
import 'package:mbsketch/features/video_annotation/application/video_document_cubit.dart';
import 'package:mbsketch/features/video_annotation/presentation/audio_editor/video_narration_leveling.dart';
import 'package:mbsketch/features/video_annotation/domain/video_annotation_document.dart';

import '../audio_leveling_test.dart' as legacy;
import 'video_audio_plan_test.dart' as fixture;

/// A prepared result can pass the shared loudness checks but fail validation at
/// an owning document boundary. Rejection must retain the review and snapshot.
class RejectingLevelingDocument implements NarrationLevelingDocument {
  RejectingLevelingDocument(this.entries);
  @override
  final List<NarrationEntry> entries;
  int attempts = 0;
  @override
  bool get isCurrent => true;
  @override
  Stream<void> get changes => const Stream.empty();
  @override
  bool apply(List<PreparedAudioLevel> results) {
    attempts++;
    throw const FormatException('Invalid loudness draft.');
  }
}

void main() {
  // Both document boundaries consume the same prepared payload contract. The
  // editor commits history immediately; video applies to its outer draft first.
  for (final video in [false, true]) {
    test(
      'leveling owner contract ($video): matching clips unchanged, one atomic apply and stale rejection',
      () async {
        late NarrationLevelingDocument source;
        final engine = legacy.TestEngine();
        final waveforms = WaveformRepository();
        final legacyOwner = video ? null : legacy.Fixture();
        final original = fixture.fixture().copyWith(
          audio: [
            for (final item in fixture.fixture().audio)
              VideoAudioPlacement(
                id: item.id,
                clip: AudioClip(
                  name: item.clip.name,
                  data: item.id == 'clip-0' ? 'quiet' : 'matched',
                  trimStart: item.clip.trimStart,
                  trimEnd: item.clip.trimEnd,
                ),
                start: item.start,
                sourceDuration: item.sourceDuration,
              ),
          ],
        );
        final owner = video ? VideoDocumentCubit(original) : null;
        final draft = owner == null
            ? null
            : VideoAudioDraftCubit(
                owner: owner,
                reader: AudioFileReader(waveforms),
              );
        source = draft == null
            ? EditorNarrationLevelingDocument(legacyOwner!.editor)
            : VideoNarrationLevelingDocument(draft);
        final cubit = AudioLevelingDraftCubit(source, waveforms, engine);
        try {
          final matched = source.entries.firstWhere(
            (e) => e.audio.clip.data == 'matched',
          );
          await cubit.analyze();
          expect(cubit.state.canApply, isTrue);
          final row = cubit.state.results.firstWhere(
            (r) => r.entry.key == matched.key,
          );
          expect(row.output, same(matched.audio.clip));
          expect(cubit.apply(), isTrue);
          expect(cubit.apply(), isFalse);
          if (draft != null) {
            expect(owner!.state.document, same(original));
            expect(owner.state.revision, 0);
            final next = draft.state.audio;
            expect(next.last, same(original.audio.last));
            expect(next.first.start, original.audio.first.start);
            expect(
              next.first.sourceDuration,
              original.audio.first.sourceDuration,
            );
            expect(
              next.first.clip.beforeLeveling,
              same(original.audio.first.clip),
            );
            expect(draft.apply(), isTrue);
            expect(owner.state.revision, 1);
            expect(owner.state.document.source, same(original.source));
            expect(owner.state.document.targets, same(original.targets));
            expect(
              owner.state.document.annotations,
              same(original.annotations),
            );
            owner.undo();
            expect(owner.state.document, same(original));
          } else {
            expect(legacyOwner!.editor.state.revision, 1);
            legacyOwner.editor.undo();
            expect(
              legacyOwner.editor.state.project,
              same(legacyOwner.cubit.source),
            );
          }
        } finally {
          await cubit.close();
          await draft?.close();
          await owner?.close();
          await legacyOwner?.close();
        }
      },
    );
  }

  test('video leveling cancels stale results and never disposes its borrowed draft', () async {
    final owner = VideoDocumentCubit(fixture.fixture());
    final draft = VideoAudioDraftCubit(
      owner: owner,
      reader: AudioFileReader(WaveformRepository()),
    );
    final source = VideoNarrationLevelingDocument(draft);
    final engine = legacy.TestEngine()..gate = Completer<void>();
    final cubit = AudioLevelingDraftCubit(
      source,
      draft.reader.waveforms,
      engine,
    );
    final pending = cubit.analyze();
    await Future<void>.delayed(Duration.zero);
    draft.clipVolume(draft.state.audio.first.id, .2);
    await Future<void>.delayed(Duration.zero);
    engine.gate!.complete();
    await pending;
    expect(cubit.stale, isTrue);
    expect(cubit.state.results, isEmpty);
    expect(cubit.apply(), isFalse);
    expect(owner.state.revision, 0);
    await cubit.close();
    expect(draft.isClosed, isFalse);
    draft.volume(.5);
    await draft.close();
    await owner.close();
  });

  for (final video in [false, true]) {
    test('matched leveling acceptance ($video) creates no mutation', () async {
      final legacyOwner = video ? null : legacy.Fixture();
      final owner = video ? VideoDocumentCubit(fixture.fixture()) : null;
      final draft = owner == null
          ? null
          : VideoAudioDraftCubit(
              owner: owner,
              reader: AudioFileReader(WaveformRepository()),
            );
      final source = draft == null
          ? EditorNarrationLevelingDocument(legacyOwner!.editor)
          : VideoNarrationLevelingDocument(draft);
      final cubit = AudioLevelingDraftCubit(
        source,
        WaveformRepository(),
        legacy.TestEngine(),
      );
      try {
        cubit.selectAll(false);
        cubit.select(
          video
              ? source.entries.first.key
              : source.entries
                    .firstWhere((e) => e.audio.clip.data == 'matched')
                    .key,
          true,
        );
        await cubit.analyze();
        expect(cubit.state.results.single.changed, isFalse);
        expect(cubit.apply(), isTrue);
        if (draft != null) {
          expect(draft.apply(), isFalse);
          expect(owner!.state.revision, 0);
        } else {
          expect(legacyOwner!.editor.state.revision, 0);
        }
      } finally {
        await cubit.close();
        await draft?.close();
        await owner?.close();
        await legacyOwner?.close();
      }
    });
  }

  test('owner validation rejection remains in the loudness review', () async {
    final document = fixture.fixture();
    final source = RejectingLevelingDocument(
      videoNarrationEntries(document, document.audio),
    );
    final cubit = AudioLevelingDraftCubit(
      source,
      WaveformRepository(),
      legacy.TestEngine(),
    );
    try {
      await cubit.analyze();
      final results = cubit.state.results;
      expect(cubit.state.canApply, isTrue);
      expect(cubit.apply(), isFalse);
      expect(source.attempts, 1);
      expect(cubit.state.error, 'Invalid loudness draft.');
      expect(cubit.state.canApply, isFalse);
      expect(cubit.state.results, orderedEquals(results));
      expect(cubit.apply(), isFalse);
      expect(source.attempts, 1);
      // A new analysis can be reviewed again; no committed document was owned.
      await cubit.analyze();
      expect(cubit.state.canApply, isTrue);
    } finally {
      await cubit.close();
    }
  });

  test(
    'video prepared payload cannot replace timing or bypass trim validation',
    () {
      final original = fixture.fixture();
      final entry = videoNarrationEntries(original, original.audio).first;
      final forged = NarrationEntry(
        entry.sceneId,
        entry.sceneName,
        entry.audio.copyWith(start: 0),
      );
      expect(
        () => leveledVideoNarration(original, original.audio, [
          PreparedAudioLevel(
            forged,
            entry.audio.clip,
            const LoudnessMeasurement(),
            const LoudnessMeasurement(),
            -16,
          ),
        ]),
        throwsFormatException,
      );
    },
  );
}
