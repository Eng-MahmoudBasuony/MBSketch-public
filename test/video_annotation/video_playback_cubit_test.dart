import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/video_annotation/domain/contracts/video_playback.dart';
import 'package:mbsketch/features/video_annotation/domain/sessions/video_playback_cubit.dart';
import 'package:mbsketch/features/video_annotation/domain/video_source.dart';

import 'video_document_test.dart' as fixture;

class Player implements VideoPlayback {
  final bus = StreamController<VideoPlaybackEvent>.broadcast(sync: true);
  Future<VideoPlaybackSurface> Function(VideoSource)? preparation;
  Future<PresentedVideoFrame> Function(SourceFrameTime)? seeking;
  Completer<void>? playResponse;
  Future<PresentedVideoFrame?> Function()? pauseSnapshot;
  int serial = 0, prepares = 0, pauses = 0, closes = 0;
  String? preparedAudio;
  double? volume;
  VideoSource? preparedSource;
  @override
  Stream<VideoPlaybackEvent> get events => bus.stream;
  @override
  Future<VideoPlaybackSurface> prepare(
    VideoSource source, {
    String? preparedAudioPath,
  }) async {
    prepares++;
    preparedSource = source;
    preparedAudio = preparedAudioPath;
    return preparation == null ? VideoPlaybackSurface(1) : preparation!(source);
  }

  PresentedVideoFrame frame(int time, {int? sequence}) => PresentedVideoFrame(
    serial: sequence ?? ++serial,
    presentationTime: fixture.us(time),
    clockTime: fixture.us(time),
    width: 100,
    height: 100,
  );
  @override
  Future<PresentedVideoFrame> seek(SourceFrameTime time) async {
    if (seeking != null) return seeking!(time);
    final source = preparedSource!;
    final clock =
        time.microseconds - source.firstPresentationTime.inMicroseconds;
    return PresentedVideoFrame(
      serial: ++serial,
      presentationTime: source.frameAt(fixture.us(clock)),
      clockTime: fixture.us(clock),
      width: source.width,
      height: source.height,
    );
  }

  @override
  Future<void> play() async {
    await playResponse?.future;
  }

  @override
  Future<PresentedVideoFrame?> pause() async {
    pauses++;
    return pauseSnapshot == null ? null : pauseSnapshot!();
  }

  @override
  Future<void> setVolume(double value) async {
    volume = value;
  }

  @override
  Future<void> close() async {
    closes++;
    await bus.close();
  }
}

void main() {
  test(
    'timeline seek retains held VFR clock and displayed frame identity',
    () async {
      final player = Player();
      final playback = VideoPlaybackCubit(player);
      addTearDown(() async {
        await playback.close();
        await player.close();
      });
      final source = fixture.source();
      await playback.load(source);
      await playback.seekTo(fixture.us(37000));
      expect(playback.state.position, fixture.us(37000));
      expect(playback.state.frame!.presentationTime, fixture.us(13000));
      await playback.seekTo(fixture.us(41000));
      expect(playback.state.position, fixture.us(41000));
      expect(playback.state.frame!.presentationTime, fixture.us(41000));
      await playback.seekTo(source.duration);
      expect(playback.state.frame!.presentationTime, source.frameTimes.last);
    },
  );

  test('frame boundary seeks retain exact rational PTS and source origin', () {
    final source = VideoSource(
      path: '/origin.mov',
      fingerprint: 'origin',
      width: 100,
      height: 100,
      duration: const Duration(seconds: 1),
      firstPresentationTime: const Duration(seconds: 2),
      frameTimes: [Duration.zero, fixture.us(33333), fixture.us(66667)],
      frameTicks: [
        SourceFrameTime(60, 30),
        SourceFrameTime(61, 30),
        SourceFrameTime(62, 30),
      ],
    );
    expect(source.seekTimeAt(fixture.us(33333)), same(source.frameTicks[1]));
    expect(
      source.seekTimeAt(fixture.us(50000)),
      SourceFrameTime(2050000, 1000000),
    );
    expect(source.seekTimeAt(source.duration), same(source.frameTicks.last));
    expect(() => source.seekTimeAt(fixture.us(-1)), throwsArgumentError);
    expect(
      () => source.seekTimeAt(const Duration(seconds: 2)),
      throwsArgumentError,
    );
  });
  test(
    'native pause snapshot publishes stopped clock only after completion',
    () async {
      final player = Player();
      final playback = VideoPlaybackCubit(player);
      addTearDown(() async {
        await playback.close();
        await player.close();
      });
      await playback.load(fixture.source());
      await playback.play();
      final stopped = Completer<PresentedVideoFrame?>();
      player.pauseSnapshot = () => stopped.future;
      final pausing = playback.pause();
      expect(playback.state.phase, VideoPlaybackPhase.pausing);
      player.bus.add(player.frame(41000));
      expect(playback.state.frame!.presentationTime, Duration.zero);
      final snapshot = PresentedVideoFrame(
        serial: ++player.serial,
        presentationTime: fixture.us(13000),
        clockTime: fixture.us(37000),
        width: 100,
        height: 100,
      );
      stopped.complete(snapshot);
      await pausing;
      expect(playback.state.phase, VideoPlaybackPhase.paused);
      expect(playback.state.frame, same(snapshot));
      expect(playback.state.position, fixture.us(37000));
    },
  );

  test('late pause snapshot cannot replace a newer seek', () async {
    final player = Player();
    final playback = VideoPlaybackCubit(player);
    addTearDown(() async {
      await playback.close();
      await player.close();
    });
    await playback.load(fixture.source());
    await playback.play();
    final stopped = Completer<PresentedVideoFrame?>();
    player.pauseSnapshot = () => stopped.future;
    final pausing = playback.pause();
    await playback.seekTo(fixture.us(41000));
    final accepted = playback.state.frame;
    stopped.complete(player.frame(13000));
    await pausing;
    expect(playback.state.frame, same(accepted));
    expect(playback.state.position, fixture.us(41000));
  });
  test(
    'prepared mix uses one player and avoids applying original gain twice',
    () async {
      final player = Player();
      final cubit = VideoPlaybackCubit(player);
      await cubit.load(
        fixture.source(),
        originalVolume: .3,
        preparedAudioPath: '/owned/mix.wav',
      );
      expect(player.preparedAudio, '/owned/mix.wav');
      expect(player.prepares, 1);
      expect(player.volume, 1);
      expect(cubit.state.phase, VideoPlaybackPhase.paused);
      await cubit.close();
      expect(player.closes, 0);
      await player.close();
    },
  );
  test('displayed VFR frames advance only playback; old serial and seeking events discarded', () async {
    final player = Player();
    final cubit = VideoPlaybackCubit(player);
    addTearDown(() async {
      await cubit.close();
      await player.close();
    });
    await cubit.load(fixture.source());
    await cubit.play();
    final next = player.frame(13000);
    player.bus.add(next);
    expect(cubit.state.frame, same(next));
    player.bus.add(player.frame(0, sequence: 1));
    expect(cubit.state.frame, same(next));
    final sought = Completer<PresentedVideoFrame>();
    player.seeking = (_) => sought.future;
    final seek = cubit.seekTo(fixture.us(75000));
    player.bus.add(player.frame(41000));
    expect(cubit.state.phase, VideoPlaybackPhase.seeking);
    final backwards = player.frame(0);
    sought.complete(backwards);
    await seek;
    expect(cubit.state.frame, same(backwards));
    expect(cubit.state.phase, VideoPlaybackPhase.paused);
    expect(player.prepares, 1);
  });
  test('source replacement and close reject late preparation without disposing borrowed player', () async {
    final player = Player();
    final cubit = VideoPlaybackCubit(player);
    final old = Completer<VideoPlaybackSurface>();
    player.preparation = (_) => old.future;
    final first = cubit.load(fixture.source());
    player.preparation = null;
    final accepted = fixture.source(fingerprint: 'new');
    await cubit.load(accepted);
    old.completeError(StateError('old failed'));
    await first;
    expect(cubit.state.source, same(accepted));
    expect(cubit.state.error, isNull);
    await cubit.close();
    expect(player.closes, 0);
    await player.close();
  });
  test('old play failure cannot overwrite a later pause; unknown frames fail closed', () async {
    final player = Player();
    final cubit = VideoPlaybackCubit(player);
    addTearDown(() async {
      await cubit.close();
      await player.close();
    });
    await cubit.load(fixture.source());
    player.playResponse = Completer<void>();
    final play = cubit.play();
    await cubit.pause();
    player.playResponse!.completeError(StateError('old play failed'));
    await play;
    expect(cubit.state.phase, VideoPlaybackPhase.paused);
    expect(cubit.state.error, isNull);
    player.playResponse = null;
    await cubit.play();
    final prior = cubit.state.frame;
    player.bus.add(player.frame(33333));
    await Future<void>.delayed(Duration.zero);
    expect(cubit.state.phase, VideoPlaybackPhase.failed);
    expect(cubit.state.frame, same(prior));
    expect(player.pauses, 2);
  });
  test(
    'end event reaches source duration; replay seeks actual first frame',
    () async {
      final player = Player();
      final cubit = VideoPlaybackCubit(player);
      addTearDown(() async {
        await cubit.close();
        await player.close();
      });
      final source = fixture.source();
      await cubit.load(source);
      await cubit.play();
      player.bus.add(const VideoPlaybackEnded());
      expect(cubit.state.phase, VideoPlaybackPhase.ended);
      expect(cubit.state.position, source.duration);
      await cubit.play();
      expect(cubit.state.phase, VideoPlaybackPhase.playing);
      expect(cubit.state.frame!.presentationTime, Duration.zero);
      expect(
        () => cubit.seekTo(fixture.us(200000)),
        throwsA(isA<ArgumentError>()),
      );
    },
  );
}
