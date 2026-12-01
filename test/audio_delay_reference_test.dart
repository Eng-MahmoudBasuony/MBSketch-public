import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/audio_timeline.dart';

void main() {
  test('export delay follows original millisecond rounding', () {
    for (final (start, milliseconds) in [
      (1 / 30, 33),
      (2 / 30, 67),
      (.0005, 0),
      (.0015, 2),
      (.0025, 2),
      (-1.0, 0),
    ]) {
      final region = AudioRegion(
        AudioClip(name: 'voice', data: ''),
        start: start,
        duration: 1,
      );
      expect(region.filter(0), contains('adelay=$milliseconds:all=1'));
    }
  });
  test(
    'decoded first sound matches original delay at fractional frames',
    () async {
      final root = await Directory.systemTemp.createTemp('mbsketch-delay-');
      try {
        for (final (start, milliseconds) in [(1 / 30, 33), (2 / 30, 67)]) {
          final region = AudioRegion(
            AudioClip(name: 'voice', data: ''),
            start: start,
            duration: .1,
          );
          final outputs = <List<int>>[];
          for (final filter in [
            '[0:a]adelay=$milliseconds:all=1[a0]',
            region.filter(0),
          ]) {
            final path = '${root.path}/out.raw';
            final result = await Process.run('ffmpeg', [
              '-v',
              'error',
              '-y',
              '-f',
              'lavfi',
              '-i',
              'aevalsrc=0.25:s=48000:d=0.1',
              '-filter_complex',
              filter,
              '-map',
              '[a0]',
              '-f',
              'f32le',
              path,
            ]);
            expect(result.exitCode, 0, reason: '${result.stderr}');
            outputs.add(await File(path).readAsBytes());
          }
          expect(outputs[1], outputs[0]);
        }
      } finally {
        await root.delete(recursive: true);
      }
    },
    skip: !const bool.fromEnvironment('NATIVE_EXPORT_TEST'),
  );
}
