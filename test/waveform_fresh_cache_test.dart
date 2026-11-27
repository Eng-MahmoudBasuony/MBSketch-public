import 'dart:io';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/infrastructure/waveform_decoder_io.dart';
import 'package:mbsketch/domain/project.dart';
import 'package:mbsketch/features/audio_leveling/infrastructure/loudness_engine.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

class _FreshPaths extends PathProviderPlatform {
  _FreshPaths(this.path);
  final String path;
  @override
  Future<String?> getTemporaryPath() async => path;
}

String _shortWave() {
  final pcm = ByteData(44 + 960 * 2);
  void tag(int offset, String value) {
    pcm.buffer.asUint8List().setRange(
      offset,
      offset + value.length,
      value.codeUnits,
    );
  }

  tag(0, 'RIFF');
  tag(8, 'WAVE');
  tag(12, 'fmt ');
  tag(36, 'data');
  pcm.setUint32(4, pcm.lengthInBytes - 8, Endian.little);
  pcm.setUint32(16, 16, Endian.little);
  pcm.setUint16(20, 1, Endian.little);
  pcm.setUint16(22, 1, Endian.little);
  pcm.setUint32(24, 48000, Endian.little);
  pcm.setUint32(28, 96000, Endian.little);
  pcm.setUint16(32, 2, Endian.little);
  pcm.setUint16(34, 16, Endian.little);
  pcm.setUint32(40, 1920, Endian.little);
  for (var offset = 44; offset < pcm.lengthInBytes; offset += 2) {
    pcm.setInt16(offset, 4000, Endian.little);
  }
  return base64Encode(pcm.buffer.asUint8List());
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'first waveform import creates an absent cache and cleans failed work',
    () async {
      final parent = await Directory.systemTemp.createTemp(
        'waveform-fresh-cache-',
      );
      final root = Directory('${parent.path}/new-container/Library/Caches/app');
      final previous = PathProviderPlatform.instance;
      PathProviderPlatform.instance = _FreshPaths(root.path);
      try {
        expect(await root.exists(), isFalse);
        if (const bool.fromEnvironment('NATIVE_EXPORT_TEST')) {
          final waveform = await IOOverrides.runZoned(
            () => decodeWaveform(_shortWave()),
            getSystemTempDirectory: () => root,
          );
          expect(waveform.duration, closeTo(.02, .001));
          expect(waveform.peaks.single, greaterThan(.05));
        } else {
          // Reaching the unregistered codec proves path preparation; the native
          // gate above verifies actual decoding through the same fresh root.
          await expectLater(
            decodeWaveform('AA=='),
            throwsA(isA<MissingPluginException>()),
          );
        }
        expect(await root.exists(), isTrue);
        expect(await root.list().toList(), isEmpty);
      } finally {
        PathProviderPlatform.instance = previous;
        await parent.delete(recursive: true);
      }
    },
  );
  test(
    'first loudness measurement creates an absent cache and cleans codec work',
    () async {
      final parent = await Directory.systemTemp.createTemp(
        'loudness-fresh-cache-',
      );
      final root = Directory('${parent.path}/new-container/Library/Caches/app');
      final previous = PathProviderPlatform.instance;
      final engine = LocalLoudnessEngine();
      PathProviderPlatform.instance = _FreshPaths(root.path);
      final clip = SceneAudioClip(
        id: 'fresh',
        start: 0,
        clip: AudioClip(name: 'voice.wav', data: _shortWave()),
        sourceDuration: .02,
      );
      try {
        expect(await root.exists(), isFalse);
        if (const bool.fromEnvironment('NATIVE_EXPORT_TEST')) {
          await IOOverrides.runZoned(
            () => engine.measure(clip),
            getSystemTempDirectory: () => root,
          );
        } else {
          await expectLater(
            engine.measure(clip),
            throwsA(isA<MissingPluginException>()),
          );
        }
        expect(await root.exists(), isTrue);
        expect(await root.list().toList(), isEmpty);
      } finally {
        await engine.close();
        PathProviderPlatform.instance = previous;
        await parent.delete(recursive: true);
      }
    },
  );
}
