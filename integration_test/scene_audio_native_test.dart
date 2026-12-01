import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mbsketch/features/scene_audio/presentation/audio_editor/audio_trim_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/media/audio_playback.dart';

// Mute synthetic sources so the native smoke test does not play user recordings.
String tone(int frequency) {
  const rate = 48000;
  final data = ByteData(44 + rate * 2);
  void text(int offset, String value) {
    for (var i = 0; i < value.length; i++) {
      data.setUint8(offset + i, value.codeUnitAt(i));
    }
  }

  text(0, 'RIFF');
  data.setUint32(4, data.lengthInBytes - 8, Endian.little);
  text(8, 'WAVEfmt ');
  data.setUint32(16, 16, Endian.little);
  data.setUint16(20, 1, Endian.little);
  data.setUint16(22, 1, Endian.little);
  data.setUint32(24, rate, Endian.little);
  data.setUint32(28, rate * 2, Endian.little);
  data.setUint16(32, 2, Endian.little);
  data.setUint16(34, 16, Endian.little);
  text(36, 'data');
  data.setUint32(40, rate * 2, Endian.little);
  for (var i = 0; i < rate; i++) {
    data.setInt16(
      44 + i * 2,
      (math.sin(2 * math.pi * frequency * i / rate) * 3000).round(),
      Endian.little,
    );
  }
  return base64Encode(data.buffer.asUint8List());
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'native trim audition stops at the selected end and scrubs independently',
    (tester) async {
      await tester.pumpWidget(const MaterialApp(home: Scaffold()));
      final playback = AudioPlayback();
      final trim = AudioTrimCubit(
        SceneAudioClip(
          id: 'trim-source',
          clip: AudioClip(name: 'trim.wav', data: tone(440), volume: 0),
          start: 0,
          sourceDuration: 1,
        ),
        playback,
      );
      try {
        trim.bounds(.1, .45);
        await trim.play();
        expect(trim.state.playing, isTrue);
        for (var i = 0; i < 20 && trim.state.playing; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 100)),
          );
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(trim.state.playing, isFalse);
        expect(trim.state.position, closeTo(.45, .02));
        trim.beginScrub();
        trim.scrub(.7);
        await trim.endScrub(.7);
        expect(trim.state.position, .7);
        expect(trim.trimmed.trimStart, .1);
        expect(trim.trimmed.trimEnd, .45);
        await trim.play(original: true);
        expect(trim.state.playing, isTrue);
        await trim.pause();
        expect(playback.voicePlayer.state, PlayerState.paused);
        expect(tester.takeException(), isNull);
      } finally {
        await trim.close();
        await playback.dispose();
      }
    },
  );
  testWidgets(
    'actual native narration sources switch with one duration response and continuous music',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: Text('Native audio validation')),
        ),
      );
      final players = <AudioPlayer>[];
      final playback = AudioPlayback(
        createPlayer: () {
          final player = AudioPlayer();
          players.add(player);
          return player;
        },
      );
      try {
        var start = 0.0;
        final clips = <SceneAudioClip>[];
        for (var i = 0; i < 3; i++) {
          final length = .5 + i * .1;
          clips.add(
            SceneAudioClip(
              id: 'clip$i',
              clip: AudioClip(
                name: 'tone$i.wav',
                data: tone(330 + 110 * i),
                volume: 0,
                trimEnd: length,
              ),
              start: start,
              sourceDuration: 1,
            ),
          );
          start += length;
        }
        final scene = Scene(audioClips: clips, holdDuration: start);
        final project = DoodleProject(
          scenes: [scene],
          music: AudioClip(name: 'music.wav', data: tone(220), volume: 0),
        );
        final plan = ProjectPlan(project, [
          SceneSegment(ScenePlan(scene, [], start), 0, 0, Transition.none),
        ], start);
        await playback.seek(plan, .1, true);
        expect(players.length, 2);
        final music = playback.musicPlayer;
        final voice = playback.voicePlayer;
        final backgroundSource = music.source;
        Source? prior;
        for (final clip in clips) {
          await playback.updateNarration(plan, clip.start + .1);
          expect(voice.source, isA<DeviceFileSource>());
          expect(voice.source, isNot(same(prior)));
          expect(
            (await voice.getDuration())!.inMilliseconds,
            closeTo(1000, 30),
          );
          expect(voice.state, PlayerState.playing);
          expect(music.source, same(backgroundSource));
          expect(music.state, PlayerState.playing);
          expect(players.length, 2);
          prior = voice.source;
        }
        await playback.pause();
        expect(voice.state, PlayerState.paused);
        expect(music.state, PlayerState.paused);
        expect(tester.takeException(), isNull);
      } finally {
        await playback.dispose();
      }
    },
  );
}
