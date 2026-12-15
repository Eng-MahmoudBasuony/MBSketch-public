import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/scene_audio/presentation/audio_editor/scene_audio_cubit.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/core/media/waveform_cubit.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/audio_timeline.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/rendering/waveform.dart';

SceneAudioClip clip(
  String id, {
  double start = 0,
  double duration = 2,
  double trim = 0,
}) => SceneAudioClip(
  id: id,
  clip: AudioClip(name: '$id.wav', data: 'AQID', trimStart: trim),
  start: start,
  sourceDuration: duration,
);

class Editor extends EditorCubit {
  Editor(super.artworks, {super.project});
  @override
  Future<void> rebuild() async {}
}

// Audio editing must compare scalar values/references, not serialize large
// source payloads or unrelated artwork just to determine whether to commit.
class NoSerializationClip extends AudioClip {
  const NoSerializationClip() : super(name: 'a.wav', data: 'AQID');
  @override
  Map<String, dynamic> toJson() => throw StateError('Unexpected serialization');
}

class Peaks extends WaveformRepository {
  @override
  Future<Waveform> load(String data) async => Waveform([.1], 2);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('adjustments from one snapshot preserve trim, gain and placement', () {
    const backup = AudioClip(name: 'original.wav', data: 'BAUG');
    const recording = AudioClip(
      name: 'a.wav',
      data: 'AQID',
      beforeLeveling: backup,
    );
    final source = Scene(
      audioClips: [clip('a', start: 1).copyWith(clip: recording)],
      audioSequential: false,
    );
    final editor = Editor(
      ArtworkStore(),
      project: DoodleProject(scenes: [source]),
    );
    final draft = SceneAudioCubit(editor, Peaks());
    addTearDown(editor.close);
    addTearDown(draft.close);

    // Multiple callbacks can use the same snapshot before the next frame.
    final displayed = draft.state.clips.single;
    draft.adjustClip(displayed, start: .25);
    draft.adjustClip(displayed, volume: .5);
    draft.adjustClip(displayed, placement: 2);
    draft.adjustClip(displayed, end: 1.75);
    final updated = draft.state.clips.single;
    expect(updated.clip.trimStart, .25);
    expect(updated.clip.trimEnd, 1.75);
    expect(updated.clip.volume, .5);
    expect(updated.clip.beforeLeveling, same(backup));
    expect(updated.start, 2);
    expect(editor.state.scene, same(source));
    expect(draft.apply(sceneDuration: 6, extendHold: false), isNull);
    expect(editor.state.scene.audioClips.single.clip.volume, .5);
    editor.undo();
    expect(editor.state.scene, same(source));
  });
  test(
    'adjustments from one snapshot ignore replaced and removed audio',
    () async {
      final source = Scene(audioClips: [clip('a')]);
      final editor = Editor(
        ArtworkStore(),
        project: DoodleProject(scenes: [source]),
      );
      final draft = SceneAudioCubit(editor, Peaks());
      addTearDown(editor.close);
      addTearDown(draft.close);

      final displayed = draft.state.clips.single;
      await draft.replace(
        displayed.id,
        SceneAudioFile('a.wav', () async => Uint8List.fromList([4, 5, 6])),
      );
      final replaced = draft.state;
      expect(replaced.clips.single.clip.data, isNot(displayed.clip.data));
      draft.adjustClip(displayed, start: .5);
      expect(draft.state, same(replaced));
      draft.remove(displayed.id);
      final removed = draft.state;
      draft.adjustClip(displayed, volume: .5);
      expect(draft.state, same(removed));
      expect(editor.state.scene, same(source));
    },
  );
  test(
    'single legacy narration survives adding multiple files in the same draft',
    () async {
      final source = Scene(
        voiceover: const AudioClip(
          name: 'original.wav',
          data: 'AQID',
          trimStart: .2,
          volume: .4,
        ),
      );
      final e = Editor(
        ArtworkStore(),
        project: DoodleProject(scenes: [source]),
      );
      final draft = SceneAudioCubit(e, Peaks());
      await draft.add([
        for (final name in ['two.wav', 'three.wav'])
          SceneAudioFile(name, () async => Uint8List.fromList([4, 5, 6])),
      ]);
      expect(draft.state.clips.map((c) => c.clip.name), [
        'original.wav',
        'two.wav',
        'three.wav',
      ]);
      expect(draft.state.clips.first.id, source.audioClips.first.id);
      expect(draft.state.clips.first.clip, same(source.voiceover));
      expect(draft.state.clips.map((c) => c.start), [0, 1.8, 3.8]);
      expect(e.state.scene, same(source));
      expect(draft.apply(sceneDuration: 8, extendHold: false), isNull);
      final reopened = Scene.fromJson(
        jsonDecode(jsonEncode(e.state.scene.toJson())),
      );
      expect(reopened.audioClips.map((c) => c.clip.name), [
        'original.wav',
        'two.wav',
        'three.wav',
      ]);
      e.undo();
      expect(e.state.scene, same(source));
      e.redo();
      expect(e.state.scene.audioClips.length, 3);
      await draft.close();
      await e.close();
    },
  );
  test('replacement retains identity gain and placement, resets trim, failed source is reversible', () async {
    final source = Scene(
      audioClips: [clip('a', start: 3, trim: .5), clip('b', start: 6)],
      audioSequential: false,
    );
    final e = Editor(ArtworkStore(), project: DoodleProject(scenes: [source]));
    final draft = SceneAudioCubit(e, Peaks());
    await draft.replace(
      'a',
      SceneAudioFile('new.wav', () async => Uint8List.fromList([4, 5, 6])),
    );
    final updated = draft.state.clips.first;
    expect(updated.id, 'a');
    expect(updated.start, 3);
    expect(updated.clip.trimStart, 0);
    expect(updated.clip.trimEnd, 0);
    expect(updated.clip.volume, source.audioClips.first.clip.volume);
    expect(draft.state.clips.last, same(source.audioClips.last));
    await draft.replace(
      'a',
      SceneAudioFile('broken.wav', () async => throw StateError('bad')),
    );
    expect(draft.state.clips.first, same(updated));
    expect(draft.state.failed, ['broken.wav']);
    expect(e.state.scene, same(source));
    expect(draft.apply(sceneDuration: 8, extendHold: false), isNull);
    e.undo();
    expect(e.state.scene, same(source));
    e.redo();
    expect(e.state.scene.audioClips.first.clip.name, 'new.wav');
    draft.remove('a');
    draft.remove('b');
    expect(
      draft.apply(sceneDuration: 8, extendHold: false),
      isNotNull,
    ); // stale after committed edit
    await draft.close();
    await e.close();
  });
  test('legacy voice trim and source metadata survive save/reopen', () {
    final old = {
      'Name': 'old',
      'Unknown': 42,
      'FlutterVoiceover': const AudioClip(
        name: 'voice',
        data: 'AQID',
        trimStart: 1,
      ).toJson(),
    };
    final s = Scene.fromJson(old);
    expect(s.audioClips.single.start, 0);
    expect(s.voiceover!.trimStart, 1);
    final restored = Scene.fromJson(jsonDecode(jsonEncode(s.toJson())));
    expect(restored.voiceover!.data, 'AQID');
    expect(restored.sourceJson['Unknown'], 42);
  });
  test('multiple placements round trip without duplicated audio payloads', () {
    final s = Scene(
      audioClips: [clip('a'), clip('b', start: 3)],
      audioSequential: false,
    );
    final j = s.toJson();
    expect(j['FlutterVoiceover'], isNull);
    final restored = Scene.fromJson(jsonDecode(jsonEncode(j)));
    expect(restored.audioClips.map((c) => c.id), ['a', 'b']);
    expect(restored.audioClips.last.start, 3);
    expect(restored.audioSequential, isFalse);
  });
  test('sequential trims and manual gaps have one timing policy', () {
    final a = arrangeSceneAudio([
      clip('a', trim: 1),
      clip('b', start: 8),
    ], true);
    expect(a.last.start, 1);
    expect(validateSceneAudio(a), isNull);
    expect(arrangeSceneAudio(a, false).last.start, 1);
    expect(validateSceneAudio([clip('a'), clip('b', start: 1)]), isNotNull);
    expect(validateSceneAudio([clip('a'), clip('b', start: 3)]), isNull);
    expect(validateSceneAudio([clip('a'), clip('a', start: 3)]), isNotNull);
  });
  test('preview and export use source trims at both clip boundaries', () {
    final s = Scene(audioClips: [clip('a', trim: 1), clip('b', start: 2)]);
    final p = ProjectPlan(DoodleProject(scenes: [s]), [
      SceneSegment(ScenePlan(s, [], 5), 0, 0, Transition.none),
    ], 5);
    for (final export in [false, true]) {
      final r = resolveAudioRegions(p, forExport: export);
      expect(r.length, 2);
      expect(r.first.sourceTime(0), 1);
      expect(r.first.sourceTime(1), isNull);
      expect(r.last.sourceTime(2), 0);
      expect(r.last.sourceTime(4), isNull);
      expect(audioMixFilter(r), contains('adelay=2000'));
    }
  });
  test(
    'draft changes apply once, cancel is untouched, stale drafts reject',
    () async {
      final source = Scene(
        audioClips: [clip('a'), clip('b', start: 2)],
        holdDuration: 1,
      );
      final e = Editor(
        ArtworkStore(),
        project: DoodleProject(scenes: [source]),
      );
      final draft = SceneAudioCubit(e, Peaks());
      draft.reorder(0, 1);
      expect(e.state.scene, same(source));
      expect(draft.apply(sceneDuration: 4, extendHold: false), isNull);
      expect(e.state.scene.audioClips.first.id, 'b');
      e.undo();
      expect(e.state.scene.audioClips.first.id, 'a');
      e.redo();
      expect(e.state.scene.audioClips.first.id, 'b');
      expect(draft.apply(sceneDuration: 4, extendHold: false), isNotNull);
      await draft.close();
      await e.close();
    },
  );
  test('explicit hold extension preserves drawing and manual gaps', () async {
    final source = Scene(
      audioClips: [clip('a', start: 3)],
      audioSequential: false,
      holdDuration: 1,
    );
    final e = Editor(ArtworkStore(), project: DoodleProject(scenes: [source]));
    final draft = SceneAudioCubit(e, Peaks());
    expect(draft.apply(sceneDuration: 3, extendHold: false), isNotNull);
    expect(e.state.scene, same(source));
    expect(draft.apply(sceneDuration: 3, extendHold: true), isNull);
    expect(e.state.scene.holdDuration, 3);
    expect(e.state.scene.audioClips.single.start, 3);
    await draft.close();
    await e.close();
  });
  test(
    'cancelled and partial imports preserve source and retain successful files',
    () async {
      final source = Scene();
      final e = Editor(
        ArtworkStore(),
        project: DoodleProject(scenes: [source]),
      );
      final draft = SceneAudioCubit(e, Peaks());
      await draft.add([
        SceneAudioFile('a.wav', () async => base64Decode('AQID')),
        SceneAudioFile('broken.wav', () async => throw StateError('failed')),
      ]);
      expect(draft.state.clips.length, 1);
      expect(draft.state.failed, ['broken.wav']);
      expect(e.state.scene, same(source));
      await draft.close();
      await e.close();
    },
  );
  test(
    'waveform cache evicts encoded sources by bytes, not only count',
    () async {
      var loads = 0;
      final repository = WaveformRepository(
        decode: (data) async {
          loads++;
          return Waveform([0], 1);
        },
      );
      final a = 'a' * (maxWaveformCacheBytes ~/ 4 + 1),
          b = 'b' * (maxWaveformCacheBytes ~/ 4 + 1);
      await repository.load(a);
      await repository.load(a);
      expect(loads, 1);
      await repository.load(b);
      await repository.load(a);
      expect(loads, 3);
    },
  );
  test(
    'FFmpeg keeps consecutive narration at constant gain with an exact gap',
    () async {
      final dir = await Directory.systemTemp.createTemp('scene-audio-mix-');
      try {
        final samples = Float32List(48000);
        samples.fillRange(0, samples.length, .25);
        final input = File('${dir.path}/source.f32');
        await input.writeAsBytes(samples.buffer.asUint8List());
        final output = File('${dir.path}/result.f32');
        final result = await Process.run('ffmpeg', [
          '-v',
          'error',
          '-f',
          'lavfi',
          '-i',
          'anullsrc',
          for (var i = 0; i < 2; i++) ...[
            '-f',
            'f32le',
            '-ar',
            '48000',
            '-ac',
            '1',
            '-i',
            input.path,
          ],
          '-filter_complex',
          audioMixFilter([
            const AudioRegion(
              AudioClip(name: 'a', data: ''),
              start: 0,
              duration: 1,
              mixGroup: 'scene',
            ),
            const AudioRegion(
              AudioClip(name: 'b', data: ''),
              start: 1.5,
              duration: 1,
              mixGroup: 'scene',
            ),
          ]),
          '-map',
          '[aout]',
          '-ac',
          '1',
          '-f',
          'f32le',
          output.path,
        ]);
        expect(result.exitCode, 0, reason: result.stderr.toString());
        final data = ByteData.sublistView(await output.readAsBytes());
        expect(data.getFloat32(24000 * 4, Endian.little), closeTo(.25, 1e-5));
        expect(data.getFloat32(60000 * 4, Endian.little), closeTo(0, 1e-5));
        expect(data.getFloat32(96000 * 4, Endian.little), closeTo(.25, 1e-5));
      } finally {
        await dir.delete(recursive: true);
      }
    },
    skip: !const bool.fromEnvironment('NATIVE_EXPORT_TEST'),
  );
  test('three real M4A imports retain timing through apply reopen and native mixing', () async {
    final dir = await Directory.systemTemp.createTemp('scene-audio-m4a-');
    final e = Editor(
      ArtworkStore(),
      project: DoodleProject(scenes: [Scene(holdDuration: .2)]),
    );
    final draft = SceneAudioCubit(e, WaveformRepository());
    try {
      final files = <SceneAudioFile>[];
      for (var i = 0; i < 3; i++) {
        final f = File('${dir.path}/part$i.m4a');
        final result = await Process.run('ffmpeg', [
          '-v',
          'error',
          '-f',
          'lavfi',
          '-i',
          'sine=frequency=${330 + i * 110}:sample_rate=${i == 1 ? 44100 : 48000}:duration=${.4 + i * .2}',
          '-ac',
          i == 1 ? '1' : '2',
          '-c:a',
          'aac',
          f.path,
        ]);
        expect(result.exitCode, 0, reason: result.stderr.toString());
        files.add(
          SceneAudioFile('part$i.m4a', f.readAsBytes, size: await f.length()),
        );
      }
      await draft.add(files);
      expect(draft.state.failed, isEmpty);
      expect(draft.state.error, isNull);
      expect(draft.state.clips.length, 3);
      var cursor = 0.0;
      for (final (i, c) in draft.state.clips.indexed) {
        expect(c.sourceDuration, closeTo(.4 + i * .2, .06));
        expect(c.start, closeTo(cursor, 1e-9));
        cursor += c.duration;
      }
      expect(draft.apply(sceneDuration: .2, extendHold: true), isNull);
      final reopened = DoodleProject.decode(
        jsonEncode(e.state.project.toJson()),
      );
      final plan = await ProjectPlan.build(reopened, ArtworkStore());
      final regions = resolveAudioRegions(plan);
      expect(regions.length, 3);
      expect(regions.last.start + regions.last.duration, closeTo(cursor, 1e-9));
      final output = File('${dir.path}/mix.f32');
      final args = <String>['-v', 'error', '-f', 'lavfi', '-i', 'anullsrc'];
      for (final (i, r) in regions.indexed) {
        final input = File('${dir.path}/reopened$i.m4a');
        await input.writeAsBytes(base64Decode(r.clip.data));
        args.addAll(['-i', input.path]);
      }
      args.addAll([
        '-filter_complex',
        audioMixFilter(regions),
        '-map',
        '[aout]',
        '-ac',
        '1',
        '-f',
        'f32le',
        output.path,
      ]);
      final mixed = await Process.run('ffmpeg', args);
      expect(mixed.exitCode, 0, reason: mixed.stderr.toString());
      final samples = ByteData.sublistView(await output.readAsBytes());
      for (final r in regions) {
        final mid = ((r.start + r.duration / 2) * 48000).round();
        var peak = 0.0;
        for (var i = mid; i < mid + 480; i++) {
          final value = samples.getFloat32(i * 4, Endian.little).abs();
          if (value > peak) peak = value;
        }
        expect(peak, greaterThan(.01));
      }
      e.undo();
      expect(e.state.scene.audioClips, isEmpty);
      e.redo();
      expect(e.state.scene.audioClips.length, 3);
    } finally {
      await draft.close();
      await e.close();
      await dir.delete(recursive: true);
    }
  }, skip: !const bool.fromEnvironment('NATIVE_EXPORT_TEST'));
  test('removing imported narration clears its external source path and undo restores it', () async {
    final source = Scene(
      sourceJson: {'VoiceoverPath': 'original.wav', 'custom': 'keep'},
      audioClips: [clip('a')],
    );
    final e = Editor(ArtworkStore(), project: DoodleProject(scenes: [source]));
    final draft = SceneAudioCubit(e, Peaks());
    draft.remove('a');
    expect(draft.apply(sceneDuration: 2, extendHold: false), isNull);
    final reopened = Scene.fromJson(
      jsonDecode(jsonEncode(e.state.scene.toJson())),
    );
    expect(reopened.audioClips, isEmpty);
    expect(reopened.sourceJson['VoiceoverPath'], isNull);
    expect(reopened.sourceJson['custom'], 'keep');
    e.undo();
    expect(e.state.scene, same(source));
    await draft.close();
    await e.close();
  });
  test(
    'legacy duration preparation without edits creates no document history',
    () async {
      final source = Scene(
        voiceover: const AudioClip(name: 'a.wav', data: 'AQID'),
      );
      final e = Editor(
        ArtworkStore(),
        project: DoodleProject(scenes: [source]),
      );
      final draft = SceneAudioCubit(e, Peaks());
      await draft.prepare();
      expect(draft.apply(sceneDuration: 3, extendHold: false), isNull);
      expect(e.state.scene, same(source));
      expect(e.state.revision, 0);
      await draft.close();
      await e.close();
    },
  );
  test(
    'applying audio edits does not serialize source assets for equality',
    () async {
      final source = Scene(
        audioClips: [
          const SceneAudioClip(
            id: 'a',
            clip: NoSerializationClip(),
            start: 0,
            sourceDuration: 2,
          ),
        ],
      );
      final e = Editor(
        ArtworkStore(),
        project: DoodleProject(scenes: [source]),
      );
      final draft = SceneAudioCubit(e, Peaks());
      draft.edit(
        'a',
        const AudioClip(name: 'a.wav', data: 'AQID', volume: .5),
        0,
      );
      expect(draft.apply(sceneDuration: 3, extendHold: false), isNull);
      expect(e.state.scene.voiceover!.volume, .5);
      e.undo();
      expect(e.state.scene, same(source));
      await draft.close();
      await e.close();
    },
  );
}
