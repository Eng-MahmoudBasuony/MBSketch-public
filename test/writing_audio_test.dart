import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/rendering/audio_timeline.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('drawing audio is silent in delays and native export follows the envelope', () async {
    final store = ArtworkStore();
    const clip = AudioClip(
      name: 'writing.wav',
      data: '',
      drawingOnly: true,
      volume: .35,
    );
    expect(AudioClip.fromJson(clip.toJson()).drawingOnly, isTrue);
    final plan = await ProjectPlan.build(
      DoodleProject(
        music: clip,
        scenes: [
          Scene(
            graphics: [
              Graphic(
                svg: '<svg width="10" height="10"><path d="M0 0L10 10"/></svg>',
                delay: 1,
                duration: 1,
              ),
            ],
          ),
        ],
      ),
      store,
    );
    final preview = resolveAudioRegions(plan).first;
    final output = resolveAudioRegions(plan, forExport: true).first;
    expect(preview.gain(.5), 0);
    expect(preview.gain(1.5), 1);
    expect(output.gain(2.2), 0);
    expect(preview.gain(1.0075), closeTo(.5, .00001));
    final result = await Process.run('ffmpeg', [
      '-v',
      'error',
      '-f',
      'lavfi',
      '-i',
      'anullsrc=r=48000:cl=mono',
      '-f',
      'lavfi',
      '-i',
      'sine=frequency=500:sample_rate=48000:duration=3',
      '-filter_complex',
      audioMixFilter([output]),
      '-map',
      '[aout]',
      '-f',
      'f32le',
      '-ac',
      '1',
      'pipe:1',
    ], stdoutEncoding: null);
    expect(result.exitCode, 0, reason: '${result.stderr}');
    final data = ByteData.sublistView(
      Uint8List.fromList(result.stdout as List<int>),
    );
    double peak(double start, double end) {
      double value = 0;
      for (var i = (start * 48000).round(); i < (end * 48000).round(); i++) {
        final x = data.getFloat32(i * 4, Endian.little).abs();
        if (x > value) value = x;
      }
      return value;
    }

    expect(peak(.2, .8), 0);
    expect(peak(1.2, 1.8), greaterThan(.01));
    expect(peak(2.1, 2.4), 0);
    store.dispose();
  });
}
