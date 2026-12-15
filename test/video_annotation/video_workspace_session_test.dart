import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/video_annotation/domain/audio/video_audio_mixer.dart';
import 'package:mbsketch/features/video_annotation/domain/audio/video_audio_plan.dart';
import 'package:mbsketch/features/video_annotation/presentation/workspace/video_workspace_session.dart';
import 'package:mbsketch/features/video_annotation/domain/video_media_session.dart';
import 'package:mbsketch/features/video_annotation/domain/contracts/video_playback.dart';
import 'package:mbsketch/features/video_annotation/domain/sessions/video_playback_cubit.dart';

import 'video_ink_plan_test.dart' as fixture;
import 'video_playback_cubit_test.dart' as fake;

class SilentMixer implements VideoAudioMixer {
  int preparations = 0;
  @override
  VideoAudioMixPreparation prepare(VideoAudioPlan plan) {
    preparations++;
    throw StateError('Silent source must not prepare audio.');
  }
}

class FailingClosePlayer extends fake.Player {
  @override
  Future<void> close() async {
    await super.close();
    throw StateError('Native close failed after releasing its resources.');
  }
}

class ControlledPausePlayer extends fake.Player {
  Completer<void>? pauseResponse;
  @override
  Future<PresentedVideoFrame?> pause() async {
    final snapshot = await super.pause();
    await pauseResponse?.future;
    return snapshot;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'audio edit awaits native pause and retains paused or ended position',
    () async {
      final player = ControlledPausePlayer();
      final session = VideoWorkspaceSession(
        document: fixture.fixture(),
        player: player,
        mixer: SilentMixer(),
      );
      addTearDown(session.close);
      expect(await session.prepareAudioEdit(), isNull);
      await session.ready;
      await session.media.playback.play();
      player.bus.add(player.frame(40000));
      player.pauseResponse = Completer<void>();
      var completed = false;
      final preparation = session.prepareAudioEdit().then((value) {
        completed = true;
        return value;
      });
      await Future<void>.delayed(Duration.zero);
      expect(completed, isFalse);
      player.pauseResponse!.complete();
      expect(await preparation, const Duration(milliseconds: 40));
      expect(session.document.state.revision, 0);
      await session.media.playback.play();
      player.bus.add(const VideoPlaybackEnded());
      expect(
        await session.prepareAudioEdit(),
        session.document.state.document.source.duration,
      );
    },
  );

  test(
    'failed pause prevents audio audition without changing the document',
    () async {
      final player = ControlledPausePlayer();
      final session = VideoWorkspaceSession(
        document: fixture.fixture(),
        player: player,
        mixer: SilentMixer(),
      );
      addTearDown(session.close);
      await session.ready;
      await session.media.playback.play();
      player.pauseResponse = Completer<void>();
      final preparation = session.prepareAudioEdit();
      player.pauseResponse!.completeError(StateError('Native pause failed'));
      expect(await preparation, isNull);
      expect(session.media.playback.state.phase, VideoPlaybackPhase.failed);
      expect(session.document.state.revision, 0);
    },
  );

  test(
    'closing the workspace rejects an outstanding audio edit request',
    () async {
      final player = ControlledPausePlayer();
      final session = VideoWorkspaceSession(
        document: fixture.fixture(),
        player: player,
        mixer: SilentMixer(),
      );
      await session.ready;
      await session.media.playback.play();
      player.pauseResponse = Completer<void>();
      final preparation = session.prepareAudioEdit();
      await session.close();
      player.pauseResponse!.complete();
      expect(await preparation, isNull);
    },
  );
  test('native close failure does not strand other workspace owners', () async {
    final session = VideoWorkspaceSession(
      document: fixture.fixture(),
      player: FailingClosePlayer(),
      mixer: SilentMixer(),
    );
    await session.ready;
    await expectLater(session.close(), throwsStateError);
    expect(session.editing.isClosed, isTrue);
    expect(session.drawing.isClosed, isTrue);
    expect(session.ink.isClosed, isTrue);
    expect(session.artwork.isDisposed, isTrue);
    expect(session.document.isClosed, isTrue);
  });
  test(
    'workspace owns local resources and keeps independent document history',
    () async {
      final player = fake.Player(), mixer = SilentMixer();
      final document = fixture.fixture();
      final session = VideoWorkspaceSession(
        document: document,
        player: player,
        mixer: mixer,
      );
      await session.ready;
      expect(session.media.state.phase, VideoMediaPhase.ready);
      expect(session.ink.state.plan!.document, same(document));
      session.document.commit(document.copyWith(title: 'changed'));
      session.document.undo();
      expect(session.document.state.document, same(document));
      final closing = session.close();
      expect(session.close(), same(closing));
      await closing;
      expect(player.closes, 1);
      expect(mixer.preparations, 0);
      expect(session.document.isClosed, isTrue);
      expect(session.ink.isClosed, isTrue);
      expect(session.artwork.isDisposed, isTrue);
    },
  );
}
