import 'dart:io';

import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/media/audio_playback.dart';

class TestPlayer implements AudioPlayer {
  final positions = StreamController<Duration>.broadcast();
  final completions = StreamController<void>.broadcast();
  Duration? naturalDuration = const Duration(seconds: 10);
  Duration? seekPosition;
  Completer<void>? loading, pausing;
  int resumes = 0, pauses = 0, loads = 0;
  final sourceStarted = Completer<void>();
  @override
  Stream<Duration> get onPositionChanged => positions.stream;
  @override
  Stream<void> get onPlayerComplete => completions.stream;
  @override
  Future<void> setSource(Source source) async {
    loads++;
    if (!sourceStarted.isCompleted) sourceStarted.complete();
    await loading?.future;
  }

  @override
  Future<void> setVolume(double value) async {}
  @override
  Future<void> setReleaseMode(ReleaseMode mode) async {}
  @override
  Future<Duration?> getDuration() async => naturalDuration;
  @override
  Future<void> seek(Duration position) async {
    seekPosition = position;
  }

  @override
  Future<void> resume() async {
    resumes++;
  }

  @override
  Future<void> pause() async {
    pauses++;
    await pausing?.future;
  }

  @override
  Future<void> stop() async {}
  @override
  Future<void> dispose() async {
    await positions.close();
    await completions.close();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

ProjectPlan plan({AudioClip? music, AudioClip? voice}) {
  final scene = Scene(voiceover: voice);
  return ProjectPlan(DoodleProject(music: music, scenes: [scene]), [
    SceneSegment(ScenePlan(scene, [], 3), 0, 0, Transition.none),
  ], 3);
}

class _AudioPaths extends PathProviderPlatform {
  _AudioPaths(this.path);
  final String path;
  @override
  Future<String?> getTemporaryPath() async => path;
}

void main() {
  test(
    'dispose waits for pending pause and late preview calls are harmless',
    () async {
      final player = TestPlayer(),
          audio = AudioPlayback(createPlayer: () => player);
      audio.musicPlayer;
      player.pausing = Completer<void>();
      final pending = audio.pause();
      var disposed = false;
      final closing = audio.dispose().then((_) => disposed = true);
      await Future<void>.delayed(Duration.zero);
      expect(disposed, isFalse);
      await audio.pause();
      await audio.seek(plan(), 0, true);
      await audio.updateNarration(plan(), 0);
      expect(player.pauses, 1);
      player.pausing!.complete();
      await pending;
      await closing;
      await audio.dispose();
      expect(disposed, isTrue);
    },
  );

  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory cache;
  late PathProviderPlatform previous;
  setUp(() async {
    cache = await Directory.systemTemp.createTemp('mbsketch-audio-playback-');
    previous = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _AudioPaths('${cache.path}/missing/cache');
  });
  tearDown(() async {
    PathProviderPlatform.instance = previous;
    await cache.delete(recursive: true);
  });

  test('unplayable music interval does not suppress narration', () async {
    final music = TestPlayer()..naturalDuration = const Duration(seconds: 1);
    final voice = TestPlayer();
    final players = [music, voice].iterator;
    final audio = AudioPlayback(
      createPlayer: () {
        players.moveNext();
        return players.current;
      },
    );
    addTearDown(audio.dispose);
    await audio.seek(
      plan(
        music: const AudioClip(name: 'music', data: '', trimStart: 2),
        voice: const AudioClip(name: 'voice', data: ''),
      ),
      .5,
      true,
    );
    expect(music.resumes, 0);
    expect(voice.resumes, 1);
    expect(voice.seekPosition, const Duration(milliseconds: 500));
  });
  test(
    'invalid voice trim end uses shared interval rules and scene cutoff',
    () async {
      final player = TestPlayer();
      final audio = AudioPlayback(createPlayer: () => player);
      addTearDown(audio.dispose);
      await audio.seek(
        plan(
          voice: const AudioClip(
            name: 'voice',
            data: '',
            trimStart: 2,
            trimEnd: 1,
          ),
        ),
        .5,
        true,
      );
      expect(player.resumes, 1);
      expect(player.seekPosition, const Duration(milliseconds: 2500));
      player.positions.add(const Duration(seconds: 5));
      await Future<void>.delayed(Duration.zero);
      expect(player.pauses, 1);
    },
  );
  test('voice beyond natural end and outside scene never resumes', () async {
    final player = TestPlayer()..naturalDuration = const Duration(seconds: 1);
    final audio = AudioPlayback(createPlayer: () => player);
    addTearDown(audio.dispose);
    final project = plan(
      voice: const AudioClip(name: 'voice', data: '', trimStart: 2),
    );
    await audio.seek(project, .5, true);
    expect(player.resumes, 0);
    await audio.seek(project, 4, true);
    expect(player.loads, 1);
  });
  test('pause during voice loading prevents stale resume', () async {
    final gate = Completer<void>();
    final player = TestPlayer()..loading = gate;
    final audio = AudioPlayback(createPlayer: () => player);
    addTearDown(audio.dispose);
    final pending = audio.seek(
      plan(
        voice: const AudioClip(name: 'voice', data: ''),
      ),
      0,
      true,
    );
    await player.sourceStarted.future;
    expect(player.loads, 1);
    await audio.pause();
    gate.complete();
    await pending;
    expect(player.resumes, 0);
    expect(player.seekPosition, isNull);
  });
  test(
    'newest queued seek owns media; pause cancels loading and queued work',
    () async {
      final gate = Completer<void>();
      final player = TestPlayer()..loading = gate;
      final audio = AudioPlayback(createPlayer: () => player);
      addTearDown(audio.dispose);
      final project = plan(
        voice: const AudioClip(name: 'voice', data: '', trimStart: 2),
      );
      final first = audio.seek(project, .1, true);
      await player.sourceStarted.future;
      final superseded = [
        for (var i = 0; i < 500; i++) audio.seek(project, .2 + i / 10000, true),
      ];
      final latest = audio.seek(project, .5, true);
      gate.complete();
      await Future.wait([first, ...superseded, latest]);
      expect(player.loads, 2);
      expect(player.resumes, 1);
      expect(player.seekPosition, const Duration(milliseconds: 2500));
      player.loading = Completer<void>();
      final cancelled = audio.seek(project, .7, true);
      for (var i = 0; i < 20 && player.loads < 3; i++) {
        await Future<void>.delayed(Duration.zero);
      }
      final queued = audio.seek(project, .8, true);
      await audio.pause();
      player.loading!.complete();
      await Future.wait([cancelled, queued]);
      expect(player.loads, 3);
      expect(player.resumes, 1);
    },
  );
  test(
    'all outstanding delayed pauses complete before a newer seek resumes',
    () async {
      final player = TestPlayer();
      final audio = AudioPlayback(createPlayer: () => player);
      addTearDown(audio.dispose);
      final project = plan(
        voice: const AudioClip(name: 'voice', data: ''),
      );
      await audio.seek(project, .1, true);
      final olderGate = Completer<void>();
      player.pausing = olderGate;
      final olderPause = audio.pause();
      player.pausing = Completer<void>();
      final pause = audio.pause();
      final seek = audio.seek(project, .3, true);
      await Future<void>.delayed(Duration.zero);
      expect(player.resumes, 1);
      player.pausing!.complete();
      await Future<void>.delayed(Duration.zero);
      expect(player.resumes, 1);
      olderGate.complete();
      await Future.wait([olderPause, pause, seek]);
      expect(player.resumes, 2);
      expect(player.seekPosition, const Duration(milliseconds: 300));
    },
  );
  test(
    'empty project can be sought without indexing a missing scene',
    () async {
      final audio = AudioPlayback(
        createPlayer: () => throw StateError('No player expected'),
      );
      addTearDown(audio.dispose);
      await audio.seek(ProjectPlan(DoodleProject(scenes: []), [], 0), 0, true);
    },
  );
  test('segment loops seek narration consistently without allocating extra players', () async {
    final music = TestPlayer(), voice = TestPlayer();
    final players = [music, voice];
    var created = 0;
    final audio = AudioPlayback(createPlayer: () => players[created++]);
    addTearDown(audio.dispose);
    final project = plan(
      music: const AudioClip(name: 'music', data: '', trimStart: 1),
      voice: const AudioClip(name: 'voice', data: '', trimStart: 2),
    );
    for (var i = 0; i < 12; i++) {
      await audio.seek(project, 1.1, true);
      expect(music.seekPosition, const Duration(milliseconds: 2100));
      expect(voice.seekPosition, const Duration(milliseconds: 3100));
      await audio.pause();
      await audio.seek(project, 1.25, true);
      expect(voice.seekPosition, const Duration(milliseconds: 3250));
    }
    expect(created, 2);
    await audio.pause();
    final resumed = voice.resumes;
    await audio.seek(project, 1.1, false);
    expect(voice.resumes, resumed);
  });
  test(
    'clip boundaries reuse narration player without restarting music',
    () async {
      final music = TestPlayer(), voice = TestPlayer();
      var created = 0;
      final audio = AudioPlayback(
        createPlayer: () => created++ == 0 ? music : voice,
      );
      addTearDown(audio.dispose);
      final scene = Scene(
        audioClips: [
          const SceneAudioClip(
            id: 'a',
            clip: AudioClip(name: 'a.wav', data: 'AQID'),
            start: 0,
            sourceDuration: 1,
          ),
          const SceneAudioClip(
            id: 'b',
            clip: AudioClip(name: 'b.wav', data: 'AQID'),
            start: 1,
            sourceDuration: 1,
          ),
        ],
      );
      final p = ProjectPlan(
        DoodleProject(
          scenes: [scene],
          music: const AudioClip(name: 'music.wav', data: 'AQID'),
        ),
        [SceneSegment(ScenePlan(scene, [], 3), 0, 0, Transition.none)],
        3,
      );
      await audio.seek(p, 0, true);
      expect(music.resumes, 1);
      expect(voice.resumes, 1);
      await audio.updateNarration(p, 1.2);
      expect(music.resumes, 1);
      expect(voice.resumes, 2);
      expect(voice.seekPosition, const Duration(milliseconds: 200));
      expect(created, 2);
      await audio.updateNarration(p, 1.3);
      expect(voice.resumes, 2);
      await audio.updateNarration(p, 2.5);
      expect(voice.resumes, 2);
      await audio.seek(p, .5, true);
      expect(voice.seekPosition, const Duration(milliseconds: 500));
    },
  );
}
