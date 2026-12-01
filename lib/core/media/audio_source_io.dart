import 'dart:convert';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:crypto/crypto.dart';
import 'package:path_provider/path_provider.dart';

import '../document/domain/project.dart';

(Uint8List, String) _decodeAudio(String encoded) {
  final bytes = base64Decode(encoded);
  return (bytes, sha256.convert(bytes).toString());
}

/// Apple/Linux BytesSource writes to a cache path without creating its parent.
/// Own staging ensures a missing cache is recreated before the player opens it.
Future<Source> prepareAudioSource(AudioClip clip) async {
  final decoded = await compute(_decodeAudio, clip.data);
  final bytes = decoded.$1;
  final root = await getTemporaryDirectory();
  final directory = Directory('${root.path}/mbsketch-audio');
  await directory.create(recursive: true);
  final ext = clip.beforeLeveling != null
      ? 'wav'
      : clip.name.split('.').last.toLowerCase();
  final suffix = {'wav', 'mp3', 'm4a', 'aac', 'ogg', 'flac'}.contains(ext)
      ? '.$ext'
      : '.audio';
  final file = File('${directory.path}/${decoded.$2}$suffix');
  if (!await file.exists() || await file.length() != bytes.length) {
    await file.writeAsBytes(bytes, flush: true);
  }
  return DeviceFileSource(file.path);
}
