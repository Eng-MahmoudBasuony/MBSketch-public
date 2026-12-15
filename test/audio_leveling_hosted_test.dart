import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/core/media/waveform_cubit.dart';
import 'package:mbsketch/features/audio_leveling/presentation/audio_leveling/audio_leveling_cubit.dart';
import 'package:mbsketch/features/audio_leveling/data/loudness_engine.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Hosted real recordings reach the selected target through one reversible document commit', () async {
    final source = DoodleProject.decode(
      await File('artifacts/scene-sync/hosted/hosted-source.mbsketch')
          .readAsString(),
    );
    final art = ArtworkStore(), engine = LocalLoudnessEngine();
    final editor = EditorCubit(art, project: source);
    final cubit = AudioLevelingCubit(editor, WaveformRepository(), engine);
    final timer = Stopwatch()..start();
    try {
      await cubit.analyze();
      final root = await Directory('artifacts/audio-leveling')
          .create(recursive: true);
      await File('${root.path}/hosted-measurements.json').writeAsString(
        const JsonEncoder.withIndent('  ').convert({
          'elapsedMs': timer.elapsedMilliseconds,
          'error': cubit.state.error,
          'targetLUFS': cubit.state.target,
          'clips': [
            for (final r in cubit.state.results)
              {
                'id': r.entry.key.$2,
                'beforeLUFS': r.before.integrated,
                'beforeTruePeak': r.before.truePeak,
                'afterLUFS': r.after.integrated,
                'afterTruePeak': r.after.truePeak,
                'changed': r.changed,
                'sourceDuration': r.entry.audio.sourceDuration,
                'trimStart': r.output.trimStart,
                'trimEnd': r.output.trimEnd,
                'start': r.entry.audio.start,
                'verified': r.atTarget,
              },
          ],
        }),
      );
      final results = cubit.state.results;
      expect(cubit.state.canApply, true, reason: cubit.state.error);
      expect(editor.state.project, same(source));
      expect(cubit.apply(), true);
      final processed = editor.state.project;
      await File('${root.path}/hosted-leveled.mbsketch')
          .writeAsString(processed.encode());
      final reopened = DoodleProject.decode(processed.encode());
      expect(
        reopened.scenes.single.audioClips.length,
        source.scenes.single.audioClips.length,
      );
      for (final row in results.where((r) => r.changed)) {
        expect(
          reopened.scenes.single.audioClips
              .firstWhere((c) => c.id == row.entry.audio.id)
              .clip
              .beforeLeveling!
              .data,
          source.scenes.single.audioClips
              .firstWhere((c) => c.id == row.entry.audio.id)
              .clip
              .data,
        );
      }
      final example = results.firstWhere((r) => r.changed);
      for (final pair in [
        ('before', example.entry.audio.clip),
        ('after', example.output),
      ]) {
        final input = File('${root.path}/excerpt-source.bin');
        await input.writeAsBytes(base64Decode(pair.$2.data));
        final rendered = await Process.run('ffmpeg', [
          '-v',
          'error',
          '-ss',
          '${pair.$2.trimStart}',
          '-i',
          input.path,
          '-t',
          '12',
          '-af',
          'volume=${pair.$2.volume}',
          '-ar',
          '48000',
          '-ac',
          '2',
          '-y',
          '${root.path}/hosted-${pair.$1}.wav',
        ]);
        expect(rendered.exitCode, 0, reason: rendered.stderr.toString());
        await input.delete();
      }
      editor.undo();
      await editor.rebuild();
      expect(editor.state.project, same(source));
      expect(editor.canUndo, false);
      editor.redo();
      await editor.rebuild();
      expect(editor.state.project, same(processed));
    } finally {
      await cubit.close();
      await engine.close();
      await editor.close();
      await art.dispose();
    }
  }, skip: !const bool.fromEnvironment('AUDIO_LEVELING_REVIEW'));
}
