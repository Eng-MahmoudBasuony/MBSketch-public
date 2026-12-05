import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/scene_audio/application/audio_clip_preparation.dart';

void main() {
  test('preset preparation retains exact bytes, asset identity and existing volume', () async {
    final requested = <String>[];
    final original = Uint8List.fromList([0, 255, 3, 7]);
    final preparation = AudioClipPreparation(
      readWritingSound: (id) async {
        requested.add(id);
        return original;
      },
    );
    final clip = await preparation.preset('soft');
    expect(requested, ['soft']);
    expect(clip.name, 'writing_soft.wav');
    expect(base64Decode(clip.data), original);
    expect(clip.volume, .35);
    expect(clip.trimStart, 0);
    expect(clip.trimEnd, 0);
  });
  test(
    'file preparation retains source name and bytes with default full volume',
    () {
      final original = Uint8List.fromList([1, 2, 255]);
      final clip = AudioClipPreparation.file('شرح.ogg', original);
      expect(clip.name, 'شرح.ogg');
      expect(base64Decode(clip.data), original);
      expect(clip.volume, 1);
    },
  );
}
