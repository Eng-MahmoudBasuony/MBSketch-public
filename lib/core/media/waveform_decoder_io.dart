import 'dart:convert';
import 'dart:io';

import 'package:ffmpeg_kit_flutter_new/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new/return_code.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter/foundation.dart';

import '../rendering/waveform.dart';

Future<Waveform> decodeWaveform(String encoded) async {
  final root = const bool.fromEnvironment('NATIVE_EXPORT_TEST')
      ? Directory.systemTemp
      : await getTemporaryDirectory();
  // The platform returns a cache path, not a promise that it already exists.
  // Fresh sandbox containers must work before any other audio tool runs.
  await root.create(recursive: true);
  final dir = await root.createTemp('mbsketch-waveform-');
  try {
    final input = File('${dir.path}/input.bin');
    final output = File('${dir.path}/wave.f32');
    await input.writeAsBytes(await compute(base64Decode, encoded));
    final args = [
      '-v',
      'error',
      '-i',
      input.path,
      '-vn',
      '-ac',
      '2',
      '-ar',
      '48000',
      '-f',
      'f32le',
      output.path,
    ];
    if (const bool.fromEnvironment('NATIVE_EXPORT_TEST')) {
      final result = await Process.run('ffmpeg', args);
      if (result.exitCode != 0) throw StateError('Audio cannot be decoded');
    } else {
      final session = await FFmpegKit.executeWithArguments(args);
      if (!ReturnCode.isSuccess(await session.getReturnCode())) {
        throw StateError('Audio cannot be decoded');
      }
    }
    return await compute(_readPeaks, output.path);
  } finally {
    await dir.delete(recursive: true);
  }
}

// Streaming PCM reduction runs on a worker, including per-sample iteration.
Future<Waveform> _readPeaks(String path) async {
  // Reduce full-band audio to peaks while streaming, without holding decoded
  // PCM in memory. Downsampling PCM first would erase high-frequency sounds.
  final peaks = <double>[];
  var peak = 0.0, bucket = 0, sampleCount = 0;
  var remainder = Uint8List(0);
  await for (final chunk in File(path).openRead()) {
    final bytes = Uint8List.fromList([...remainder, ...chunk]);
    final complete = bytes.length - bytes.length % 4;
    final data = ByteData.sublistView(bytes);
    for (var offset = 0; offset < complete; offset += 4) {
      final value = data.getFloat32(offset, Endian.little).abs();
      if (value.isFinite && value > peak) peak = value;
      sampleCount++;
      if (++bucket == 1920) {
        peaks.add(peak.clamp(0, 1));
        peak = 0;
        bucket = 0;
      }
    }
    remainder = Uint8List.fromList(bytes.sublist(complete));
  }
  if (bucket > 0) peaks.add(peak.clamp(0, 1));
  return Waveform(peaks, sampleCount / 96000);
}
