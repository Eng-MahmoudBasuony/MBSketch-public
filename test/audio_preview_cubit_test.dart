import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/scene_audio/application/ports/audio_preview_playback.dart';
import 'package:mbsketch/features/scene_audio/presentation/preset_picker/audio_preview_cubit.dart';

class PreviewPlayback implements AudioPreviewPlayback {
  final completions = StreamController<void>.broadcast();
  final prepared = <AudioClip>[];
  int resumes = 0, stops = 0, disposals = 0;
  Completer<void>? pendingPrepare;
  @override
  Stream<void> get completed => completions.stream;
  @override
  Future<void> stop() async {
    stops++;
  }

  @override
  Future<void> prepare(AudioClip clip) async {
    prepared.add(clip);
    await pendingPrepare?.future;
  }

  @override
  Future<void> resume() async {
    resumes++;
  }

  @override
  Future<void> dispose() async {
    disposals++;
    await completions.close();
  }
}

void main() {
  test('latest preview wins over a pending asset read without creating a stale player', () async {
    final first = Completer<AudioClip>();
    final player = PreviewPlayback();
    final requested = <String>[];
    final cubit = AudioPreviewCubit(
      readPreset: (id) {
        requested.add(id);
        return id == 'pencil'
            ? first.future
            : Future.value(
                const AudioClip(name: 'soft.wav', data: 'soft', volume: .35),
              );
      },
      createPlayback: () => player,
    );
    cubit.toggle('pencil');
    await pumpEventQueue();
    cubit.toggle('soft');
    first.complete(const AudioClip(name: 'pencil.wav', data: 'pencil'));
    await pumpEventQueue();
    expect(requested, ['pencil', 'soft']);
    expect(player.prepared.map((clip) => clip.name), ['soft.wav']);
    expect(player.resumes, 1);
    expect(cubit.state.id, 'soft');
    expect(cubit.state.loading, false);
    await cubit.close();
    expect(player.disposals, 1);
  });
  test(
    'closing during source preparation waits then disposes without resuming',
    () async {
      final player = PreviewPlayback()..pendingPrepare = Completer<void>();
      final cubit = AudioPreviewCubit(
        readPreset: (_) async =>
            const AudioClip(name: 'soft.wav', data: 'soft'),
        createPlayback: () => player,
      );
      cubit.toggle('soft');
      await pumpEventQueue();
      final closing = cubit.close();
      player.pendingPrepare!.complete();
      await closing;
      expect(player.resumes, 0);
      expect(player.disposals, 1);
      expect(cubit.isClosed, true);
      cubit.toggle('pencil');
      expect(player.prepared, hasLength(1));
    },
  );
  test(
    'same preview toggles off and playback completion clears the selection',
    () async {
      final player = PreviewPlayback();
      final cubit = AudioPreviewCubit(
        readPreset: (_) async =>
            const AudioClip(name: 'soft.wav', data: 'soft'),
        createPlayback: () => player,
      );
      cubit.toggle('soft');
      await pumpEventQueue();
      cubit.toggle('soft');
      await pumpEventQueue();
      expect(cubit.state.id, isNull);
      expect(player.resumes, 1);
      cubit.toggle('soft');
      await pumpEventQueue();
      player.completions.add(null);
      await pumpEventQueue();
      expect(cubit.state.id, isNull);
      await cubit.close();
    },
  );
}
