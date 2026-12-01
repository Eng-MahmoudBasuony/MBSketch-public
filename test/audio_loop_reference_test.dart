import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/audio_timeline.dart';

void main() {
  test('music loops preserve trimmed samples; original input trim stops early', () async {
    final root = await Directory.systemTemp.createTemp(
      'mbsketch-loop-reference-',
    );
    Future<void> ffmpeg(List<String> args) async {
      final result = await Process.run('ffmpeg', [
        '-v',
        'error',
        '-y',
        ...args,
      ]);
      expect(result.exitCode, 0, reason: '${result.stderr}');
    }

    try {
      final source = Float32List(48000);
      for (var i = 0; i < source.length; i++) {
        source[i] = (i % 997) / 2000;
      }
      final raw = File('${root.path}/input.f32');
      await raw.writeAsBytes(source.buffer.asUint8List());
      final wav = '${root.path}/input.wav';
      await ffmpeg([
        '-f',
        'f32le',
        '-ar',
        '48000',
        '-ac',
        '1',
        '-i',
        raw.path,
        '-c:a',
        'pcm_f32le',
        wav,
      ]);
      for (final (start, end) in [(0.0, 0.0), (.25, 0.0), (.25, .75)]) {
        final region = AudioRegion(
          AudioClip(
            name: 'input.wav',
            data: '',
            trimStart: start,
            trimEnd: end,
          ),
          start: 0,
          duration: 3,
          loop: true,
        );
        final actual = '${root.path}/actual.f32';
        await ffmpeg([
          '-i',
          wav,
          '-filter_complex',
          region.filter(0),
          '-map',
          '[a0]',
          '-f',
          'f32le',
          actual,
        ]);
        final bytes = await File(actual).readAsBytes();
        expect(bytes.length, 144000 * 4);
        final offset = (start * 48000).round();
        final length = ((end > start ? end : 1) * 48000).round() - offset;
        final expected = Float32List(144000);
        for (var i = 0; i < expected.length; i++) {
          expected[i] = source[offset + i % length];
        }
        expect(
          bytes,
          expected.buffer.asUint8List(),
          reason: 'trim $start to $end',
        );

        // VideoExporter.cs uses BuildTrimArgs before -stream_loop -1 -i.
        // The untrimmed case matches; input -t limits the trimmed case instead
        // of restarting the interval. Preserve the working application loop.
        if (start == 0 || end > start) {
          final reference = '${root.path}/reference.f32';
          await ffmpeg([
            if (start > 0) ...['-ss', '$start'],
            if (end > start) ...['-t', '${end - start}'],
            '-stream_loop',
            '-1',
            '-i',
            wav,
            '-t',
            '3',
            '-f',
            'f32le',
            reference,
          ]);
          final original = await File(reference).readAsBytes();
          if (start == 0) {
            expect(original, bytes);
          } else {
            expect(original.length, length * 4);
            expect(original, bytes.sublist(0, original.length));
          }
        }
      }
    } finally {
      await root.delete(recursive: true);
    }
  }, skip: !const bool.fromEnvironment('NATIVE_EXPORT_TEST'));
}
