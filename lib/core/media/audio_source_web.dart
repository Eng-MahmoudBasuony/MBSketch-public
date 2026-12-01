import 'dart:convert';

import 'package:audioplayers/audioplayers.dart';

import '../document/domain/project.dart';

Future<Source> prepareAudioSource(AudioClip clip) async => BytesSource(
  base64Decode(clip.data),
  mimeType: clip.beforeLeveling != null ? 'audio/wav' : null,
);
