import 'dart:convert';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/media/audio_source.dart';

class _Paths extends PathProviderPlatform {
  _Paths(this.path);
  final String path;
  @override
  Future<String?> getTemporaryPath() async => path;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'recreates absent cache and restores exact embedded audio after eviction',
    () async {
      final root = await Directory.systemTemp.createTemp(
        'mbsketch-audio-source-',
      );
      final previous = PathProviderPlatform.instance;
      PathProviderPlatform.instance = _Paths('${root.path}/absent/nested');
      try {
        final clip = AudioClip(
          name: 'voice.wav',
          data: base64Encode([1, 2, 3, 4]),
        );
        final source = await prepareAudioSource(clip) as DeviceFileSource;
        expect(await File(source.path).readAsBytes(), [1, 2, 3, 4]);
        expect(source.path.endsWith('.wav'), isTrue);
        await File(source.path).parent.delete(recursive: true);
        final restored = await prepareAudioSource(clip) as DeviceFileSource;
        expect(await File(restored.path).readAsBytes(), [1, 2, 3, 4]);
      } finally {
        PathProviderPlatform.instance = previous;
        await root.delete(recursive: true);
      }
    },
  );
}
