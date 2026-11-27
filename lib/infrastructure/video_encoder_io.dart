import '../domain/mp4_encoding.dart';
import '../domain/video_format.dart';
import '../engine/audio_timeline.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import '../engine/timeline.dart';
import 'export_cancellation.dart';
import 'ffmpeg_frame_pipe.dart';
import '../engine/export_timeline.dart';

bool get supportsMp4 => true;
bool get supportsProRes =>
    Platform.isMacOS || Platform.isIOS || Platform.isAndroid;
Future<Uint8List> encodeProRes(
  ProjectPlan plan,
  Stream<Uint8List> frames,
  void Function(double) progress, {
  ExportCancellation? cancellation,
}) => _encodeVideo(
  plan,
  frames,
  progress,
  cancellation: cancellation,
  proRes: true,
);

Future<Uint8List> encodeMp4(
  ProjectPlan plan,
  Stream<Uint8List> frames,
  void Function(double) progress, {
  ExportCancellation? cancellation,
  Mp4Encoding? encoding,
}) async {
  if (plan.project.settings.isTransparent) {
    throw UnsupportedError(
      'MP4 does not preserve transparency. Choose ProRes 4444 MOV or PNG frames.',
    );
  }
  return _encodeVideo(
    plan,
    frames,
    progress,
    cancellation: cancellation,
    encoding: encoding,
  );
}

Future<Uint8List> _encodeVideo(
  ProjectPlan plan,
  Stream<Uint8List> frames,
  void Function(double) progress, {
  ExportCancellation? cancellation,
  bool proRes = false,
  Mp4Encoding? encoding,
}) async {
  if (proRes &&
      plan.project.settings.isTransparent &&
      !plan.project.settings.movCodec.supportsAlpha) {
    throw UnsupportedError('Transparency requires ProRes 4444 or 4444 XQ.');
  }
  cancellation?.check();
  void Function()? removeCancellation;
  final parent = await Directory(
    '${(await getTemporaryDirectory()).path}/opendoodler-exports',
  ).create(recursive: true);
  final dir = await parent.createTemp('session-');
  Process? process;
  try {
    final size = plan.project.settings.outputSize;
    final output = '${dir.path}/video.${proRes ? 'mov' : 'mp4'}';
    final args = [
      '-hide_banner',
      '-loglevel',
      'error',
      '-y',
      '-f',
      'rawvideo',
      '-pixel_format',
      'rgba',
      '-video_size',
      '${size.width.round()}x${size.height.round()}',
      '-framerate',
      plan.project.settings.videoRate.ffmpeg,
      '-i',
      'pipe:0',
    ];
    final regions = resolveAudioRegions(plan, forExport: true);
    for (var i = 0; i < regions.length; i++) {
      final path = '${dir.path}/audio$i.bin';
      await File(path).writeAsBytes(base64Decode(regions[i].clip.data));
      args.addAll(['-i', path]);
    }
    if (regions.isNotEmpty) {
      args.addAll([
        '-filter_complex',
        audioMixFilter(regions),
        '-map',
        '0:v',
        '-map',
        '[aout]',
        '-c:a',
        proRes ? 'pcm_s16le' : 'aac',
        if (!proRes && encoding != null) ...['-b:a', '${encoding.audioKbps}k'],
        '-ar',
        '${proRes ? plan.project.settings.audioSampleRate : (plan.project.settings.audioSampleRate > 48000 ? 48000 : plan.project.settings.audioSampleRate)}',
        '-ac',
        '${plan.project.settings.audioChannels}',
      ]);
    }
    args.addAll([
      if (proRes) ...[
        '-c:v',
        plan.project.settings.movCodec == MovCodec.uncompressed
            ? 'v210'
            : 'prores_ks',
        if (plan.project.settings.movCodec != MovCodec.uncompressed) ...[
          '-profile:v',
          '${plan.project.settings.movCodec.profile}',
        ],
        '-pix_fmt',
        plan.project.settings.movCodec.supportsAlpha
            ? 'yuva444p10le'
            : 'yuv422p10le',
        if (plan.project.settings.movCodec.supportsAlpha) ...[
          '-alpha_bits',
          '16',
        ],
        '-vendor',
        'apl0',
        '-vf',
        'scale=out_color_matrix=bt709:out_range=tv',
        '-color_primaries',
        'bt709',
        '-color_trc',
        'bt709',
        '-colorspace',
        'bt709',
        '-color_range',
        'tv',
      ] else ...[
        '-c:v',
        'libx264',
        '-preset',
        'veryfast',
        '-pix_fmt',
        'yuv420p',
        ...?encoding?.videoArguments(plan.project.settings.videoRate.fps),
      ],
      '-t',
      '${exportFrameCount(plan) / plan.project.settings.videoRate.fps}',
      '-timecode',
      plan.project.settings.startTimecode,
      '-movflags',
      '+faststart+write_colr',
      output,
    ]);
    if (!const bool.fromEnvironment('NATIVE_EXPORT_TEST')) {
      await encodeFramesWithBundledFfmpeg(args, frames, cancellation);
      return await File(output).readAsBytes();
    }
    final candidates = [
      if (Platform.isMacOS) '/opt/homebrew/bin/ffmpeg',
      if (Platform.isMacOS) '/usr/local/bin/ffmpeg',
      'ffmpeg',
    ];
    Object? lastError;
    for (final binary in candidates) {
      try {
        process = await Process.start(binary, args);
        break;
      } on ProcessException catch (e) {
        lastError = e;
      }
    }
    if (process == null) {
      throw StateError('FFmpeg is required for MP4 export. $lastError');
    }
    final running = process;
    removeCancellation = cancellation?.listen(() => running.kill());
    final errors = running.stderr.transform(utf8.decoder).join();
    final stdoutDrain = running.stdout.drain<void>();
    await running.stdin.addStream(frames);
    await running.stdin.close();
    final exit = await running.exitCode;
    await stdoutDrain;
    final error = await errors;
    cancellation?.check();
    if (exit != 0) throw StateError('Video encoding failed: $error');
    return await File(output).readAsBytes();
  } catch (_) {
    cancellation?.check();
    rethrow;
  } finally {
    removeCancellation?.call();
    process?.kill();
    if (await dir.exists()) await dir.delete(recursive: true);
  }
}
