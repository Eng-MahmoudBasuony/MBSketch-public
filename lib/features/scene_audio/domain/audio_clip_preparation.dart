import 'dart:convert';
import 'dart:typed_data';

import '../../../core/document/domain/project.dart';

/// Original audio is embedded without transcoding or imposing a new size cap.
class AudioClipPreparation {
  const AudioClipPreparation({required this.readWritingSound});
  final Future<Uint8List> Function(String id) readWritingSound;

  Future<AudioClip> preset(String id) async => AudioClip(
    name: 'writing_$id.wav',
    data: base64Encode(await readWritingSound(id)),
    volume: .35,
  );

  static AudioClip file(String name, Uint8List bytes) =>
      AudioClip(name: name, data: base64Encode(bytes));
}
