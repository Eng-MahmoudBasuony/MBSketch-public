import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/video_annotation/domain/audio/video_audio_plan.dart';
import 'package:mbsketch/features/video_annotation/domain/video_annotation_document.dart';
import 'package:mbsketch/features/video_annotation/domain/video_source.dart';
import 'package:mbsketch/features/video_annotation/data/native_video_audio_mixer.dart';

Uint8List constantWav(double amplitude, int seconds) {
  const rate = 48000;
  final data = ByteData(44 + rate * seconds * 2);
  void text(int offset, String value) {
    for (var i = 0; i < value.length; i++) {
      data.setUint8(offset + i, value.codeUnitAt(i));
    }
  }

  text(0, 'RIFF');
  data.setUint32(4, data.lengthInBytes - 8, Endian.little);
  text(8, 'WAVEfmt ');
  data.setUint32(16, 16, Endian.little);
  data.setUint16(20, 1, Endian.little);
  data.setUint16(22, 1, Endian.little);
  data.setUint32(24, rate, Endian.little);
  data.setUint32(28, rate * 2, Endian.little);
  data.setUint16(32, 2, Endian.little);
  data.setUint16(34, 16, Endian.little);
  text(36, 'data');
  data.setUint32(40, data.lengthInBytes - 44, Endian.little);
  for (var i = 44; i < data.lengthInBytes; i += 2) {
    data.setInt16(i, (amplitude * 32767).round(), Endian.little);
  }
  return data.buffer.asUint8List();
}

VideoAnnotationDocument document(String path, {bool original = true}) =>
    VideoAnnotationDocument(
      id: 'mix-test',
      title: 'mix',
      source: VideoSource(
        path: path,
        fingerprint: 'fixture',
        width: 1920,
        height: 1080,
        duration: const Duration(seconds: 4),
        hasAudio: original,
        frameTimes: [Duration.zero],
      ),
      originalAudioVolume: 1,
      drawingSettings: const ProjectSettings(audioChannels: 1),
      audio: [
        VideoAudioPlacement(
          id: 'voice',
          clip: AudioClip(
            name: 'voice',
            data: base64Encode(constantWav(.4, 3)),
            trimStart: 1,
            trimEnd: 2,
            volume: .5,
          ),
          start: const Duration(seconds: 1),
          sourceDuration: const Duration(seconds: 3),
        ),
      ],
    );

void main() {
  const enabled = bool.fromEnvironment('NATIVE_EXPORT_TEST');
  test(
    'real drawing-gated PCM uses movie-clock windows after trim and delay',
    () async {
      final base = document('/unused', original: false);
      final voice = base.audio.single;
      final gated = base.copyWith(
        audio: [
          VideoAudioPlacement(
            id: voice.id,
            start: voice.start,
            sourceDuration: voice.sourceDuration,
            clip: AudioClip(
              name: voice.clip.name,
              data: voice.clip.data,
              trimStart: voice.clip.trimStart,
              trimEnd: voice.clip.trimEnd,
              volume: voice.clip.volume,
              drawingOnly: true,
            ),
          ),
        ],
      );
      final prepared = await const NativeVideoAudioMixer()
          .prepare(
            VideoAudioPlan.prepare(
              gated,
              drawingWindows: [(1.2, 1.4), (1.6, 1.8)],
            ),
          )
          .result;
      try {
        final process = await Process.start('ffmpeg', [
          '-v',
          'error',
          '-i',
          prepared.path,
          '-f',
          's16le',
          '-ac',
          '1',
          'pipe:1',
        ]);
        final bytes = BytesBuilder();
        final out = process.stdout.forEach(bytes.add);
        final errors = process.stderr.drain<void>();
        expect(await process.exitCode, 0);
        await Future.wait([out, errors]);
        final pcm = ByteData.sublistView(bytes.takeBytes());
        double at(double seconds) =>
            pcm.getInt16((seconds * 48000).round() * 2, Endian.little) / 32767;
        expect(pcm.lengthInBytes, 4 * 48000 * 2);
        for (final time in [.5, 1.05, 1.415, 1.5, 1.815, 1.95, 3.0]) {
          expect(
            at(time),
            closeTo(0, .002),
            reason: 'Silent outside pen activity at $time',
          );
        }
        for (final time in [1.3, 1.7]) {
          expect(
            at(time),
            closeTo(.2, .002),
            reason: 'Original trim/gain during drawing at $time',
          );
        }
        expect(gated.audio.single.clip.data, voice.clip.data);
        expect(gated.audio.single.start, voice.start);
      } finally {
        final path = prepared.path;
        await prepared.close();
        expect(await File(path).exists(), isFalse);
      }
    },
    skip: !enabled,
  );
  test(
    'real PCM retains trim, delay, gain and shared lane EOF normalization',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'video-mix-test-',
      );
      final source = File('${directory.path}/source.wav');
      final bytes = constantWav(.4, 4);
      await source.writeAsBytes(bytes);
      final prepared = await const NativeVideoAudioMixer()
          .prepare(VideoAudioPlan.prepare(document(source.path)))
          .result;
      try {
        final process = await Process.start('ffmpeg', [
          '-v',
          'error',
          '-i',
          prepared.path,
          '-f',
          's16le',
          '-ac',
          '1',
          'pipe:1',
        ]);
        final samples = BytesBuilder();
        final stdout = process.stdout.forEach(samples.add);
        final stderr = process.stderr.drain<void>();
        expect(await process.exitCode, 0);
        await Future.wait([stdout, stderr]);
        final pcm = ByteData.sublistView(samples.takeBytes());
        double at(double seconds) =>
            pcm.getInt16((seconds * 48000).round() * 2, Endian.little) / 32767;
        expect(pcm.lengthInBytes, 4 * 48000 * 2);
        expect(at(.5), closeTo(.2, .002));
        expect(at(1.5), closeTo(.3, .002));
        expect(at(3), closeTo(.4, .002));
        expect(await source.readAsBytes(), bytes);
      } finally {
        final preparedPath = prepared.path;
        await prepared.close();
        await prepared.close();
        expect(await File(preparedPath).exists(), isFalse);
        await directory.delete(recursive: true);
      }
    },
    skip: !enabled,
  );

  test('cancelled preparation cannot transfer a prepared file', () async {
    final job = const NativeVideoAudioMixer().prepare(
      VideoAudioPlan.prepare(document('/unused', original: false)),
    );
    final result = expectLater(
      job.result,
      throwsA(isA<VideoAudioMixCancelled>()),
    );
    job.cancel();
    job.cancel();
    await result;
  });
}
