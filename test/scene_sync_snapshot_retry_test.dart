import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/scene_sync/domain/sessions/scene_sync_cubit.dart';

import 'scene_sync_cubit_test.dart' show SyncFixture;

void main() {
  test(
    'a failed scene capture can retry and successful captures stay cached',
    () async {
      final fixture = SyncFixture();
      addTearDown(fixture.close);
      var attempts = 0;
      final session = SceneSyncCubit(
        editor: fixture.editor,
        speech: fixture.speech,
        linker: fixture.linker,
        waveforms: fixture.waveforms,
        snapshot: () async {
          if (++attempts == 1) throw StateError('capture unavailable');
          return Uint8List(1);
        },
      );
      addTearDown(session.close);
      await session.analyze();
      expect(fixture.linker.calls, 0);
      await session.analyze();
      expect(session.state.canApply, isTrue);
      expect(attempts, 2);
      session.setInput(script: 'another meaning');
      await session.analyze();
      expect(fixture.linker.calls, 2);
      expect(attempts, 2);
    },
  );
}
