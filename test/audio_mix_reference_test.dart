import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/audio_timeline.dart';

void main() {
  test('multi-track export matches original normalization and zero dropout transition', () async {
    final dir = await Directory.systemTemp.createTemp(
      'mbsketch-mix-reference-',
    );
    try {
      Future<List<int>> render(String filter, String name) async {
        final path = '${dir.path}/$name.f32';
        final result = await Process.run('ffmpeg', [
          '-v',
          'error',
          '-y',
          '-f',
          'lavfi',
          '-i',
          'anullsrc=r=48000:cl=mono',
          '-f',
          'lavfi',
          '-i',
          'aevalsrc=0.4:s=48000:d=3',
          '-f',
          'lavfi',
          '-i',
          'aevalsrc=0.2:s=48000:d=1',
          '-filter_complex',
          filter,
          '-map',
          '[aout]',
          '-ac',
          '1',
          '-ar',
          '48000',
          '-f',
          'f32le',
          path,
        ]);
        expect(result.exitCode, 0, reason: '${result.stderr}');
        return File(path).readAsBytes();
      }

      // Mirrors VideoExporter: music volume, delayed narration and amix with
      // default normalization, longest duration and no dropout transition.
      final reference = await render(
        '[1:a]volume=0.5[bg];[2:a]adelay=1000:all=1[vo0];[bg][vo0]amix=inputs=2:duration=longest:dropout_transition=0[aout]',
        'original',
      );
      final actual = await render(
        audioMixFilter([
          const AudioRegion(
            AudioClip(name: 'music', data: '', volume: .5),
            start: 0,
            duration: 3,
          ),
          const AudioRegion(
            AudioClip(name: 'voice', data: ''),
            start: 1,
            duration: 1,
          ),
        ]),
        'mbsketch',
      );
      expect(actual.length, reference.length);
      final expected = ByteData.sublistView(Uint8List.fromList(reference));
      final output = ByteData.sublistView(Uint8List.fromList(actual));
      for (var i = 0; i < actual.length; i += 4) {
        expect(
          output.getFloat32(i, Endian.little),
          closeTo(expected.getFloat32(i, Endian.little), 1e-6),
          reason: 'sample ${i ~/ 4}',
        );
      }
      for (final entry in {0.5: .1, 1.5: .2, 2.5: .2}.entries) {
        expect(
          output.getFloat32((entry.key * 48000).round() * 4, Endian.little),
          closeTo(entry.value, 1e-6),
        );
      }
    } finally {
      await dir.delete(recursive: true);
    }
  }, skip: !const bool.fromEnvironment('NATIVE_EXPORT_TEST'));
}
