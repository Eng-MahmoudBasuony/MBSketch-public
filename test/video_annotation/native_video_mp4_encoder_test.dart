import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/video_format.dart';
import 'package:mbsketch/core/media/export_cancellation.dart';
import 'package:mbsketch/features/video_annotation/domain/export/video_export_schedule.dart';
import 'package:mbsketch/features/video_annotation/domain/video_source.dart';
import 'package:mbsketch/features/video_annotation/data/native_video_mp4_encoder.dart';

import 'native_audio_mixer_test.dart' show constantWav;

VideoExportSchedule schedule(VideoRate rate) => VideoExportSchedule(
  VideoSource(
    path: '/source',
    fingerprint: 'fixture',
    width: 100,
    height: 100,
    duration: const Duration(microseconds: 103457),
    frameTimes: [Duration.zero],
  ),
  rate,
);
Stream<Uint8List> frames(int count) async* {
  for (var i = 0; i < count; i++) {
    final bytes = Uint8List(100 * 100 * 4)..fillRange(0, 100 * 100 * 4, 255);
    for (var p = 0; p < bytes.length; p += 4) {
      bytes[p] = i * 50;
    }
    yield bytes;
  }
}

void main() {
  test('encoded MP4 retains every scheduled frame and exact fractional final duration with audio', () async {
    final directory = await Directory.systemTemp.createTemp(
      'video-encoder-test-',
    );
    addTearDown(() => directory.delete(recursive: true));
    final audio = File('${directory.path}/audio.wav');
    await audio.writeAsBytes(constantWav(.2, 1));
    for (final rate in [VideoRate.standard, VideoRate.ntsc30]) {
      final plan = schedule(rate);
      final result = await const NativeVideoMp4Encoder().encode(
        schedule: plan,
        frames: frames(plan.frameCount),
        cancellation: ExportCancellation(),
        preparedAudioPath: audio.path,
        audioChannels: 1,
      );
      try {
        final probe = await Process.run('/opt/homebrew/bin/ffprobe', [
          '-v',
          'error',
          '-count_frames',
          '-show_streams',
          '-show_format',
          '-of',
          'json',
          result.path,
        ]);
        expect(probe.exitCode, 0);
        final metadata = jsonDecode(probe.stdout as String) as Map;
        final streams = (metadata['streams'] as List).cast<Map>();
        final video = streams.singleWhere(
          (stream) => stream['codec_type'] == 'video',
        );
        final sound = streams.singleWhere(
          (stream) => stream['codec_type'] == 'audio',
        );
        expect(int.parse(video['nb_read_frames'] as String), plan.frameCount);
        expect(video['duration_ts'], plan.source.duration.inMicroseconds);
        expect(video['time_base'], '1/1000000');
        expect(video['width'], 100);
        expect(sound['sample_rate'], '48000');
        expect(sound['channels'], 1);
        expect(
          double.parse(sound['duration'] as String),
          closeTo(.103457, .001),
        );
      } finally {
        final closing = result.close();
        expect(result.close(), same(closing));
        await closing;
        expect(await File(result.path).exists(), isFalse);
      }
    }
  }, skip: !const bool.fromEnvironment('NATIVE_EXPORT_TEST'));
  test('short stream fails without transferring staged output', () async {
    final plan = schedule(VideoRate.standard);
    await expectLater(
      const NativeVideoMp4Encoder().encode(
        schedule: plan,
        frames: frames(1),
        cancellation: ExportCancellation(),
      ),
      throwsStateError,
    );
  }, skip: !const bool.fromEnvironment('NATIVE_EXPORT_TEST'));
}
