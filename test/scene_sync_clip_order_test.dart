import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/scene_sync/domain/sessions/scene_sync_cubit.dart';

import 'scene_sync_cubit_test.dart' show FakeSpeech, SyncFixture;

class _SlowCancellation extends FakeSpeech {
  final release = Completer<void>();

  @override
  Future<void> cancel() async {
    if (++cancellations == 1) await release.future;
  }
}

void main() {
  test('a late cancellation cannot overwrite a newer narration edit', () async {
    final fixture = SyncFixture();
    addTearDown(fixture.close);
    final speech = _SlowCancellation();
    final session = SceneSyncCubit(
      editor: fixture.editor,
      speech: speech,
      linker: fixture.linker,
      waveforms: fixture.waveforms,
      snapshot: () async => Uint8List(1),
    );
    addTearDown(session.close);
    final original = session.state.clips;
    expect(original, isNotEmpty);
    final removal = session.setClips([]);
    await session.setClips(original);
    speech.release.complete();
    await removal;
    expect(session.state.clips, orderedEquals(original));
  });
}
