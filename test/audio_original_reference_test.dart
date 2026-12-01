import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/audio_timeline.dart';

void main() {
  test('trim output samples match original C# input trim arguments', () async {
    final cases = jsonDecode(
      File('test/reference/audio_trim.json').readAsStringSync(),
    ) as List;
    expect(cases.length, 16);
    final root = await Directory.systemTemp.createTemp(
      'mbsketch-trim-reference-',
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
      final data = Float32List(48000 * 3);
      for (var i = 0; i < data.length; i++) {
        data[i] = (i % 997) / 2000;
      }
      final raw = File('${root.path}/source.f32');
      await raw.writeAsBytes(data.buffer.asUint8List());
      final wav = '${root.path}/source.wav';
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
      for (final c in cases) {
        final start = (c['start'] as num).toDouble(),
            end = (c['end'] as num).toDouble();
        final originalArgs = (c['args'] as String).trim();
        final reference = '${root.path}/reference.f32';
        final actual = '${root.path}/actual.f32';
        await ffmpeg([
          if (originalArgs.isNotEmpty) ...originalArgs.split(RegExp(r'\s+')),
          '-i',
          wav,
          '-t',
          '2',
          '-ac',
          '1',
          '-ar',
          '48000',
          '-f',
          'f32le',
          reference,
        ]);
        final region = AudioRegion(
          AudioClip(
            name: 'source.wav',
            data: '',
            trimStart: start,
            trimEnd: end,
          ),
          start: 0,
          duration: 2,
        );
        await ffmpeg([
          '-i',
          wav,
          '-filter_complex',
          region.filter(0),
          '-map',
          '[a0]',
          '-ac',
          '1',
          '-ar',
          '48000',
          '-f',
          'f32le',
          actual,
        ]);
        expect(
          await File(actual).readAsBytes(),
          await File(reference).readAsBytes(),
          reason: 'start=$start end=$end',
        );
      }
    } finally {
      await root.delete(recursive: true);
    }
  }, skip: !const bool.fromEnvironment('NATIVE_EXPORT_TEST'));
}
