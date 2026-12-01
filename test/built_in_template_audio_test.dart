import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/audio_timeline.dart';
import 'package:mbsketch/features/library/data/built_in_templates.dart';
import 'package:mbsketch/core/rendering/export_timeline.dart';
import 'package:mbsketch/core/rendering/timeline.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'Dart lesson mixes owner narration with quieter drawing ambience',
    () async {
      final scene = await BuiltInTemplates.load(
        BuiltInTemplates.dartAsyncGenerators,
      );
      final music = await BuiltInTemplates.suggestedMusic(
        BuiltInTemplates.dartAsyncGenerators,
      );
      final project = BuiltInTemplates.applySuggestedMusic(
        DoodleProject(
          settings: const ProjectSettings(hand: 4),
          scenes: [scene],
        ),
        music,
      );
      final store = ArtworkStore();
      final directory = await Directory.systemTemp.createTemp(
        'mbsketch-dart-lesson-',
      );
      try {
        final plan = await ProjectPlan.build(project, store);
        expect(plan.duration, greaterThanOrEqualTo(64.8));
        final regions = resolveAudioRegions(plan, forExport: true);
        expect(regions.map((region) => region.clip.name), [
          'writing_pencil.wav',
          'dart-async-generators-narration.m4a',
        ]);
        expect(regions.first.drawingWindows, isNotEmpty);
        expect(regions.last.drawingWindows, isNull);
        final filter = audioMixFilter(regions);
        expect(filter, contains('volume=0.22'));

        final writing = File('${directory.path}/writing.wav');
        final narration = File('${directory.path}/narration.m4a');
        await writing.writeAsBytes(base64Decode(music!.data));
        await narration.writeAsBytes(base64Decode(scene.voiceover!.data));
        final result = await Process.run('ffmpeg', [
          '-v',
          'error',
          '-f',
          'lavfi',
          '-i',
          'anullsrc=r=48000:cl=mono',
          '-i',
          writing.path,
          '-i',
          narration.path,
          '-filter_complex',
          filter,
          '-map',
          '[aout]',
          '-ac',
          '1',
          '-f',
          'f32le',
          'pipe:1',
        ], stdoutEncoding: null);
        expect(result.exitCode, 0, reason: '${result.stderr}');
        final output = result.stdout as List<int>;
        expect(output.length ~/ 4, exportFrameCount(plan) * 1600);
        expect(output.any((byte) => byte != 0), true);
      } finally {
        await store.dispose();
        await directory.delete(recursive: true);
      }
    },
    skip: !const bool.fromEnvironment('NATIVE_EXPORT_TEST'),
  );
}
