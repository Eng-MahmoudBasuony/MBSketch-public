import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../../../infrastructure/export_cancellation.dart';
import '../../../infrastructure/ffmpeg_frame_pipe.dart';
import '../application/video_export_schedule.dart';
import '../application/video_mp4_encoder.dart';

class NativeVideoMp4Encoder implements VideoMp4Encoder {
  const NativeVideoMp4Encoder();
  @override
  Future<EncodedVideo> encode({
    required VideoExportSchedule schedule,
    required Stream<Uint8List> frames,
    required ExportCancellation cancellation,
    String? preparedAudioPath,
    int audioChannels = 2,
  }) async {
    final source = schedule.source;
    if (source.width.isOdd ||
        source.height.isOdd ||
        audioChannels < 1 ||
        audioChannels > 2 ||
        (preparedAudioPath?.isEmpty ?? false)) {
      throw ArgumentError('Unsupported MP4 dimensions or audio configuration.');
    }
    cancellation.check();
    final directory = await Directory.systemTemp.createTemp(
      'mbsketch-video-encoding-',
    );
    final output = _EncodedVideo(directory, '${directory.path}/output.mp4');
    var completed = 0;
    final checked = frames.map((frame) {
      cancellation.check();
      if (frame.length != source.width * source.height * 4 ||
          completed >= schedule.frameCount) {
        throw StateError('Rendered export frames do not match the schedule.');
      }
      completed++;
      return frame;
    });
    final args = [
      '-hide_banner', '-loglevel', 'error', '-f', 'rawvideo',
      '-pixel_format',
      'rgba',
      '-video_size',
      '${source.width}x${source.height}',
      '-framerate', schedule.rate.ffmpeg, '-i', 'pipe:0',
      if (preparedAudioPath != null) ...[
        '-i',
        preparedAudioPath,
        '-map',
        '0:v',
        '-map',
        '1:a',
        '-c:a',
        'aac',
        '-af',
        'atrim=duration=${source.duration.inMicroseconds / Duration.microsecondsPerSecond},asetpts=PTS-STARTPTS',
        '-ar',
        '48000',
        '-ac',
        '$audioChannels',
      ],
      '-c:v', 'libx264', '-preset', 'veryfast', '-pix_fmt', 'yuv420p',
      // No reordering: MP4 sample durations can end at the source boundary
      // without changing DTS/CTS of neighbouring B-frames.
      '-bf', '0', '-enc_time_base:v', '1:1000000', '-fps_mode', 'passthrough',
      '-bsf:v',
      "setts=duration='min(${schedule.rate.denominator}*1000000/${schedule.rate.numerator},${source.duration.inMicroseconds}-PTS)'",
      '-video_track_timescale', '1000000', '-movie_timescale', '1000000',
      '-movflags', '+faststart', output.path,
    ];
    try {
      if (const bool.fromEnvironment('NATIVE_EXPORT_TEST')) {
        await _cli(args, checked, cancellation);
      } else {
        await encodeFramesWithBundledFfmpeg(args, checked, cancellation);
      }
      cancellation.check();
      if (completed != schedule.frameCount ||
          await File(output.path).length() == 0) {
        throw StateError('Encoded export is incomplete.');
      }
      return output;
    } catch (_) {
      await output.close();
      cancellation.check();
      rethrow;
    }
  }

  static Future<void> _cli(
    List<String> arguments,
    Stream<Uint8List> frames,
    ExportCancellation cancellation,
  ) async {
    Process? process;
    for (final binary in [
      if (Platform.isMacOS) '/opt/homebrew/bin/ffmpeg',
      if (Platform.isMacOS) '/usr/local/bin/ffmpeg',
      'ffmpeg',
    ]) {
      try {
        process = await Process.start(binary, arguments);
        break;
      } on ProcessException {
        // This is the existing native-export test gate, never a shipping fallback.
      }
    }
    if (process == null) throw StateError('Test FFmpeg is unavailable.');
    final running = process;
    final errors = <int>[];
    final stderr = running.stderr.listen((chunk) {
      final remaining = 4096 - errors.length;
      if (remaining > 0) errors.addAll(chunk.take(remaining));
    });
    final stdout = running.stdout.drain<void>();
    final remove = cancellation.listen(
      () => running.kill(ProcessSignal.sigterm),
    );
    try {
      await running.stdin.addStream(frames);
      await running.stdin.close();
      final code = await running.exitCode;
      await stdout;
      cancellation.check();
      if (code != 0) {
        throw StateError(
          'Video encoding failed: ${utf8.decode(errors, allowMalformed: true)}',
        );
      }
    } finally {
      remove();
      running.kill(ProcessSignal.sigterm);
      final deadline = Timer(
        const Duration(seconds: 2),
        () => running.kill(ProcessSignal.sigkill),
      );
      try {
        await running.exitCode;
        await stderr.cancel();
      } finally {
        deadline.cancel();
      }
    }
  }
}

class _EncodedVideo implements EncodedVideo {
  _EncodedVideo(this.directory, this.path);
  final Directory directory;
  @override
  final String path;
  Future<void>? _closing;
  @override
  Future<void> close() => _closing ??= _dispose();
  Future<void> _dispose() async {
    if (await directory.exists()) await directory.delete(recursive: true);
  }
}
