import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/video_annotation/domain/video_annotation_document.dart';
import 'package:mbsketch/features/video_annotation/domain/audio/video_audio_mixer.dart';
import 'package:mbsketch/features/video_annotation/domain/audio/video_audio_plan.dart';
import 'package:mbsketch/features/video_annotation/domain/video_media_session.dart';
import 'package:mbsketch/features/video_annotation/domain/contracts/video_playback.dart';

import 'video_audio_plan_test.dart' as fixture;
import 'video_playback_cubit_test.dart' as playback_fixture;

class Prepared implements PreparedVideoAudio {
  Prepared(this.path, this.player);
  @override
  final String path;
  final playback_fixture.Player player;
  bool closed = false;
  @override
  Future<void> close() async {
    // The test player relinquishes the prior path at prepare and all paths at
    // close. Deletion while still borrowed would fail this ownership contract.
    expect(player.preparedAudio != path || player.closes > 0, isTrue);
    closed = true;
  }
}

class Operation implements VideoAudioMixPreparation {
  final completion = Completer<PreparedVideoAudio>();
  bool cancelled = false;
  @override
  Future<PreparedVideoAudio> get result => completion.future;
  @override
  void cancel() => cancelled = true;
}

class Mixer implements VideoAudioMixer {
  final operations = <Operation>[];
  final plans = <VideoAudioPlan>[];
  @override
  VideoAudioMixPreparation prepare(VideoAudioPlan plan) {
    plans.add(plan);
    final operation = Operation();
    operations.add(operation);
    return operation;
  }
}

Future<void> until(bool Function() predicate) async {
  for (var i = 0; i < 30 && !predicate(); i++) {
    await Future<void>.delayed(Duration.zero);
  }
  expect(predicate(), isTrue);
}

void main() {
  test('reuse waits for an obsolete native handoff before restoring installed audio', () async {
    final player = playback_fixture.Player(), mixer = Mixer();
    final session = VideoMediaSession(player: player, mixer: mixer);
    addTearDown(session.close);
    final base = fixture.fixture().copyWith(audio: []);
    await session.update(base);
    final native = Completer<VideoPlaybackSurface>();
    player.preparation = (_) => native.future;
    final replaced = session.update(base.copyWith(originalAudioVolume: .2));
    await until(() => player.prepares == 2);
    final restored = session.update(base);
    player.preparation = null;
    native.complete(VideoPlaybackSurface(1));
    await Future.wait([replaced, restored]);
    expect(player.prepares, 3);
    expect(player.volume, base.originalAudioVolume);
    expect(session.state.phase, VideoMediaPhase.ready);
    expect(mixer.operations, isEmpty);
  });
  test('gated activity pauses before preparation, reuses unchanged mix and invalidates changed windows', () async {
    final player = playback_fixture.Player(), mixer = Mixer();
    final session = VideoMediaSession(player: player, mixer: mixer);
    addTearDown(session.close);
    final base = fixture.fixture();
    final clip = base.audio.first;
    final document = base.copyWith(
      audio: [
        VideoAudioPlacement(
          id: clip.id,
          start: clip.start,
          sourceDuration: clip.sourceDuration,
          clip: AudioClip(
            name: clip.clip.name,
            data: clip.clip.data,
            trimStart: 1,
            trimEnd: 3,
            drawingOnly: true,
          ),
        ),
      ],
    );
    await session.update(base.copyWith(audio: []));
    await session.playback.play();
    final activity = Completer<List<(double, double)>>();
    var activityRequested = false;
    final first = session.update(
      document,
      prepareDrawingWindows: () {
        activityRequested = true;
        return activity.future;
      },
    );
    expect(session.state.phase, VideoMediaPhase.preparing);
    await until(() => activityRequested);
    expect(player.pauses, 1);
    expect(mixer.operations, isEmpty);
    activity.complete([(2.0, 2.5)]);
    await until(() => mixer.operations.length == 1);
    expect(mixer.plans.single.inputs.last.region.drawingWindows, [(0.0, .5)]);
    mixer.operations.single.completion.complete(
      Prepared('/gated/first', player),
    );
    await first;
    await session.update(
      document.copyWith(title: 'metadata'),
      prepareDrawingWindows: () => throw StateError('Must reuse activity'),
    );
    expect(mixer.operations.length, 1);
    final changed = document.copyWith(annotations: []);
    await session.update(
      changed,
      prepareDrawingWindows: () async => [(2.0, 2.5)],
    );
    expect(player.prepares, 2);
    final replacement = session.update(changed, drawingWindows: [(3.0, 3.5)]);
    await until(() => mixer.operations.length == 2);
    mixer.operations.last.completion.complete(
      Prepared('/gated/second', player),
    );
    await replacement;
    expect(player.prepares, 3);
    expect(mixer.plans.last.inputs.last.region.drawingWindows, [(1.0, 1.5)]);
  });
  test('obsolete ink activity cannot publish a stale mix or error', () async {
    final player = playback_fixture.Player(), mixer = Mixer();
    final session = VideoMediaSession(player: player, mixer: mixer);
    addTearDown(session.close);
    final base = fixture.fixture().copyWith(audio: []);
    // Even an external slow activity callback is invoked only for gated clips.
    await session.update(
      base,
      prepareDrawingWindows: () => throw StateError('Unused callback'),
    );
    expect(session.state.phase, VideoMediaPhase.ready);
    final audio = fixture.fixture().audio.first;
    final gated = base.copyWith(
      audio: [
        VideoAudioPlacement(
          id: audio.id,
          start: audio.start,
          sourceDuration: audio.sourceDuration,
          clip: AudioClip(
            name: 'pencil',
            data: audio.clip.data,
            drawingOnly: true,
          ),
        ),
      ],
    );
    final old = Completer<List<(double, double)>>();
    var oldRequested = false;
    final first = session.update(
      gated,
      prepareDrawingWindows: () {
        oldRequested = true;
        return old.future;
      },
    );
    await until(() => oldRequested);
    await session.update(base);
    old.completeError(StateError('Obsolete ink failure'));
    await first;
    expect(session.state.phase, VideoMediaPhase.ready);
    expect(mixer.operations, isEmpty);
    expect(player.prepares, 1);
  });
  test(
    'audio replacement restores clock inside a long held VFR image',
    () async {
      final player = playback_fixture.Player(), mixer = Mixer();
      final session = VideoMediaSession(player: player, mixer: mixer);
      addTearDown(session.close);
      final document = fixture.fixture().copyWith(audio: []);
      await session.update(document);
      await session.playback.seekTo(const Duration(seconds: 4));
      expect(session.playback.state.position, const Duration(seconds: 4));
      expect(session.playback.state.frame!.presentationTime, Duration.zero);
      await session.update(document.copyWith(originalAudioVolume: .8));
      expect(session.state.phase, VideoMediaPhase.ready);
      expect(session.playback.state.position, const Duration(seconds: 4));
      expect(session.playback.state.frame!.presentationTime, Duration.zero);
      expect(player.prepares, 2);
      expect(mixer.operations, isEmpty);
    },
  );
  test(
    'original-only video opens without PCM preparation and keeps its gain',
    () async {
      final player = playback_fixture.Player(), mixer = Mixer();
      final session = VideoMediaSession(player: player, mixer: mixer);
      final document = fixture.fixture().copyWith(audio: []);
      await session.update(document);
      expect(mixer.operations, isEmpty);
      expect(player.preparedAudio, isNull);
      expect(player.volume, document.originalAudioVolume);
      expect(session.state.phase, VideoMediaPhase.ready);
      await session.update(document.copyWith(title: 'metadata'));
      expect(player.prepares, 1);
      await session.update(document.copyWith(originalAudioVolume: 0));
      expect(mixer.operations, isEmpty);
      expect(player.volume, 0);
      await session.close();
      expect(player.closes, 1);
    },
  );
  test('metadata edits reuse audio and playback; gain invalidates once and releases media in order', () async {
    final player = playback_fixture.Player(), mixer = Mixer();
    final session = VideoMediaSession(player: player, mixer: mixer);
    final document = fixture.fixture();
    final first = session.update(document);
    await until(() => mixer.operations.isNotEmpty);
    final prepared = Prepared('/prepared/first', player);
    mixer.operations.single.completion.complete(prepared);
    await first;
    expect(session.state.phase, VideoMediaPhase.ready);
    await session.update(document.copyWith(title: 'changed metadata'));
    expect(mixer.operations.length, 1);
    expect(player.prepares, 1);
    expect(prepared.closed, isFalse);
    final second = session.update(document.copyWith(originalAudioVolume: .8));
    await until(() => mixer.operations.length == 2);
    final replacement = Prepared('/prepared/second', player);
    mixer.operations.last.completion.complete(replacement);
    await second;
    expect(prepared.closed, isTrue);
    expect(replacement.closed, isFalse);
    expect(player.prepares, 2);
    await session.close();
    expect(player.closes, 1);
    expect(replacement.closed, isTrue);
  });
  test('superseded preparation cannot load stale media; close waits for cancellation and frees resources', () async {
    final player = playback_fixture.Player(), mixer = Mixer();
    final session = VideoMediaSession(player: player, mixer: mixer);
    final document = fixture.fixture();
    final first = session.update(document);
    await until(() => mixer.operations.length == 1);
    final second = session.update(document.copyWith(originalAudioVolume: .2));
    await until(() => mixer.operations.length == 2);
    expect(mixer.operations.first.cancelled, isTrue);
    final stale = Prepared('/prepared/stale', player);
    mixer.operations.first.completion.complete(stale);
    await first;
    expect(stale.closed, isTrue);
    expect(player.prepares, 0);
    final closing = session.close();
    expect(session.close(), same(closing));
    await until(() => mixer.operations.last.cancelled);
    final late = Prepared('/prepared/late', player);
    mixer.operations.last.completion.complete(late);
    await second;
    await closing;
    expect(late.closed, isTrue);
    expect(player.closes, 1);
    expect(player.prepares, 0);
  });
}
