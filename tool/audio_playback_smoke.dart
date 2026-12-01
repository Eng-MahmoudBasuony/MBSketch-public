// Native-only smoke entry point. Build separately and run under an isolated
// bundle identifier. Emits audio-smoke.json in that app's support directory.
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:path_provider/path_provider.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/media/audio_playback.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    const MaterialApp(
      home: Scaffold(body: Center(child: Text('Audio playback verification'))),
    ),
  );
  final folder = await getApplicationSupportDirectory();
  final report = File('${folder.path}/audio-smoke.json');
  final player = AudioPlayer();
  final playback = AudioPlayback(createPlayer: () => player);
  try {
    final data = ByteData(44 + 44100 * 2);
    void text(int offset, String value) {
      for (var i = 0; i < value.length; i++) {
        data.setUint8(offset + i, value.codeUnitAt(i));
      }
    }

    text(0, 'RIFF');
    data.setUint32(4, data.lengthInBytes - 8, Endian.little);
    text(8, 'WAVE');
    text(12, 'fmt ');
    data.setUint32(16, 16, Endian.little);
    data.setUint16(20, 1, Endian.little);
    data.setUint16(22, 1, Endian.little);
    data.setUint32(24, 22050, Endian.little);
    data.setUint32(28, 44100, Endian.little);
    data.setUint16(32, 2, Endian.little);
    data.setUint16(34, 16, Endian.little);
    text(36, 'data');
    data.setUint32(40, 88200, Endian.little);
    for (var i = 0; i < 44100; i++) {
      data.setInt16(
        44 + i * 2,
        (sin(i * 2 * pi * 440 / 22050) * 3000).round(),
        Endian.little,
      );
    }
    final scene = Scene();
    final plan = ProjectPlan(
      DoodleProject(
        scenes: [scene],
        music: AudioClip(
          name: 'smoke.wav',
          data: base64Encode(data.buffer.asUint8List()),
        ),
      ),
      [SceneSegment(ScenePlan(scene, [], 2), 0, 0, Transition.none)],
      2,
    );
    await playback.seek(plan, 0, true).timeout(const Duration(seconds: 15));
    await Future<void>.delayed(const Duration(milliseconds: 750));
    final duration = await player.getDuration();
    final position = await player.getCurrentPosition();
    final playing = player.state == PlayerState.playing;
    await playback.pause();
    final passed =
        playing &&
        (position?.inMilliseconds ?? 0) > 300 &&
        (duration?.inMilliseconds ?? 0) >= 1900;
    await report.writeAsString(
      jsonEncode({
        'passed': passed,
        'playing': playing,
        'durationMs': duration?.inMilliseconds,
        'positionMs': position?.inMilliseconds,
        'paused': player.state == PlayerState.paused,
      }),
    );
  } catch (error, stack) {
    await report.writeAsString(
      jsonEncode({'passed': false, 'error': '$error', 'stack': '$stack'}),
    );
  } finally {
    await playback.dispose();
    exit(0);
  }
}
