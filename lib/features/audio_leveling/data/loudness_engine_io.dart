import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:ffmpeg_kit_flutter_new/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new/return_code.dart';

import '../../../core/document/domain/project.dart';
import '../domain/audio_leveling.dart';
import 'loudness_engine.dart';

bool get supportsLoudnessLeveling =>
    Platform.isMacOS || Platform.isIOS || Platform.isAndroid;

const _sampleRate = 48000;
const _maximumClipBytes = 128 * 1024 * 1024;
const _measurementCacheEntries = 32;
const _preparedLoudnessAccuracy = .2;
const _oversampledPeakLimit =
    .8; // Resampling margin; final true peak is verified.
const _renderPeak = -1.2; // Headroom for final resampling/PCM quantization.

String _fingerprint(List<Object> values) => sha256
    .convert(utf8.encode('${values.join(":")}:stereo-48000-loudnorm-v1'))
    .toString();

class LoudnessCancelled implements Exception {}

/// Owns native jobs and temporary files, never a document or playback resource.
/// All PCM processing is performed by FFmpeg; encoded payload work uses workers.
class LocalLoudnessEngine implements LoudnessEngine {
  final _measurements = <String, LoudnessMeasurement>{};
  Process? _process;
  int? _sessionId;
  int _generation = 0;
  bool _closed = false;
  void _check(int generation) {
    if (_closed || generation != _generation) throw LoudnessCancelled();
  }

  Future<Directory> _directory() async {
    final root = const bool.fromEnvironment('NATIVE_EXPORT_TEST')
        ? Directory.systemTemp
        : await getTemporaryDirectory();
    // A fresh sandbox may return an app cache path before creating it.
    await root.create(recursive: true);
    return root.createTemp('mbsketch-loudness-');
  }

  Future<String> _run(List<String> args, int token) async {
    _check(token);
    if (const bool.fromEnvironment('NATIVE_EXPORT_TEST')) {
      final process = await Process.start('ffmpeg', args);
      _process = process;
      try {
        if (token != _generation || _closed) process.kill();
        final stderr = process.stderr.transform(utf8.decoder).join();
        final stdout = process.stdout.transform(utf8.decoder).join();
        final code = await process.exitCode;
        final logs = await stderr;
        await stdout;
        _check(token);
        if (code != 0) {
          throw const FormatException('Unable to process recording.');
        }
        return logs;
      } finally {
        if (identical(_process, process)) _process = null;
      }
    }
    final done = Completer<void>();
    final session = await FFmpegKit.executeWithArgumentsAsync(args, (_) {
      if (!done.isCompleted) done.complete();
    });
    final id = session.getSessionId();
    _sessionId = id;
    try {
      if (token != _generation || _closed) await FFmpegKit.cancel(id);
      await done.future;
      _check(token);
      if (!ReturnCode.isSuccess(await session.getReturnCode())) {
        throw const FormatException('Unable to process recording.');
      }
      return await session.getAllLogsAsString() ?? '';
    } finally {
      if (_sessionId == id) _sessionId = null;
    }
  }

  String _trim(SceneAudioClip audio) =>
      'atrim=start=${audio.clip.trimStart}:end=${audio.clip.trimEnd > 0 ? audio.clip.trimEnd.clamp(0, audio.sourceDuration) : audio.sourceDuration},asetpts=PTS-STARTPTS';
  LoudnessMeasurement _measurement(String logs) {
    final marker = logs.lastIndexOf('"input_i"');
    if (marker < 0) {
      throw const FormatException('Unable to measure recording loudness.');
    }
    final start = logs.lastIndexOf('{', marker);
    final end = logs.indexOf('}', marker);
    final values = jsonDecode(logs.substring(start, end + 1)) as Map;
    double? value(String key) {
      final result = double.tryParse(values[key].toString());
      return result != null && result.isFinite ? result : null;
    }

    return LoudnessMeasurement(
      integrated: value('input_i'),
      truePeak: value('input_tp'),
      range: value('input_lra') ?? 0,
      threshold: value('input_thresh') ?? -70,
    );
  }

  @override
  Future<LoudnessMeasurement> measure(SceneAudioClip audio) async {
    if (audio.clip.volume == 0) return const LoudnessMeasurement();
    final token = _generation;
    final key = await compute(_fingerprint, <Object>[
      audio.clip.data,
      audio.clip.trimStart,
      audio.clip.trimEnd,
      audio.clip.volume,
      audio.sourceDuration,
    ]);
    _check(token);
    if (_measurements.remove(key) case final LoudnessMeasurement cached) {
      _measurements[key] = cached;
      return cached;
    }
    final directory = await _directory();
    try {
      final input = File('${directory.path}/source.bin');
      await input.writeAsBytes(await compute(base64Decode, audio.clip.data));
      _check(token);
      final logs = await _run([
        '-hide_banner',
        '-nostats',
        '-i',
        input.path,
        '-vn',
        '-af',
        'aformat=channel_layouts=stereo,aresample=$_sampleRate,${_trim(audio)},volume=${audio.clip.volume},loudnorm=I=$defaultNarrationLufs:TP=$_renderPeak:LRA=50:print_format=json',
        '-f',
        'null',
        '-',
      ], token);
      final result = _measurement(logs);
      _measurements[key] = result;
      if (_measurements.length > _measurementCacheEntries) {
        _measurements.remove(_measurements.keys.first);
      }
      return result;
    } finally {
      await directory.delete(recursive: true);
    }
  }

  @override
  Future<AudioClip> render(
    SceneAudioClip audio,
    double target,
    LoudnessMeasurement measured,
  ) async {
    if (!validNarrationTarget(target) ||
        !measured.audible ||
        audio.clip.volume <= 0) {
      throw const FormatException('Invalid loudness draft.');
    }
    final token = _generation;
    if (audio.sourceDuration * _sampleRate * 4 > _maximumClipBytes) {
      throw const FormatException(
        'Recording is too large for lossless leveling.',
      );
    }
    final directory = await _directory();
    try {
      final input = File('${directory.path}/source.bin');
      await input.writeAsBytes(await compute(base64Decode, audio.clip.data));
      _check(token);
      final output = File('${directory.path}/leveled.wav');
      final end = audio.clip.trimEnd > 0
          ? audio.clip.trimEnd.clamp(0, audio.sourceDuration)
          : audio.sourceDuration;
      var offset = 0.0;
      AudioClip? result;
      for (var attempt = 0; attempt < 3; attempt++) {
        final norm =
            'loudnorm=I=$target:TP=$_renderPeak:LRA=50:measured_I=${measured.integrated}:measured_TP=${measured.truePeak}:measured_LRA=${measured.range}:measured_thresh=${measured.threshold}:offset=0:linear=true';
        final filter =
            '[0:a]aformat=channel_layouts=stereo,aresample=$_sampleRate,volume=${audio.clip.volume},asplit=3[p][m][s];'
            '[p]atrim=end=${audio.clip.trimStart},asetpts=PTS-STARTPTS[p0];'
            '[m]${_trim(audio)},$norm,volume=${offset}dB,aresample=192000,alimiter=limit=$_oversampledPeakLimit:level=false:latency=true,aresample=$_sampleRate,apad=whole_dur=${audio.duration},atrim=end=${audio.duration}[m0];'
            '[s]atrim=start=$end,asetpts=PTS-STARTPTS[s0];'
            '[p0][m0][s0]concat=n=3:v=0:a=1,apad=whole_dur=${audio.sourceDuration},atrim=end=${audio.sourceDuration}[out]';
        await _run([
          '-hide_banner',
          '-nostats',
          '-y',
          '-i',
          input.path,
          '-filter_complex',
          filter,
          '-map',
          '[out]',
          '-ar',
          '$_sampleRate',
          '-ac',
          '2',
          '-c:a',
          'pcm_s16le',
          output.path,
        ], token);
        if (await output.length() > _maximumClipBytes) {
          throw const FormatException(
            'Recording is too large for lossless leveling.',
          );
        }
        final data = await compute(base64Encode, await output.readAsBytes());
        _check(token);
        result = AudioClip(
          name: audio.clip.name,
          data: data,
          trimStart: audio.clip.trimStart,
          trimEnd: audio.clip.trimEnd,
          drawingOnly: audio.clip.drawingOnly,
          beforeLeveling: audio.clip.beforeLeveling ?? audio.clip,
        );
        final verified = await measure(audio.copyWith(clip: result));
        if (verified.matches(target) &&
            (verified.integrated! - target).abs() <=
                _preparedLoudnessAccuracy) {
          return result;
        }
        if (!verified.audible) break;
        offset = (offset + target - verified.integrated!).clamp(-10, 10);
      }
      // Return measured evidence for review; the controller rejects a mismatch.
      return result!;
    } finally {
      await directory.delete(recursive: true);
    }
  }

  @override
  Future<void> cancel() async {
    _generation++;
    _process?.kill();
    final id = _sessionId;
    if (id != null) await FFmpegKit.cancel(id);
  }

  @override
  Future<void> close() async {
    _closed = true;
    await cancel();
    _measurements.clear();
  }
}
