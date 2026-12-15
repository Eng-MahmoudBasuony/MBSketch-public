import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/startup/presentation/startup/startup_cubit.dart';

void main() {
  test(
    'successful phases run exactly once without an artificial delay',
    () async {
      final stages = <StartupStage>[];
      final boot = StartupCubit((stage) async => stages.add(stage));
      await boot.start();
      expect(boot.state.ready, true);
      expect(stages, StartupStage.values);
      await boot.start();
      expect(stages, StartupStage.values);
      await boot.close();
    },
  );
  test(
    'retry resumes failed phase and preserves completed dependencies',
    () async {
      final stages = <StartupStage>[];
      var fail = true;
      final boot = StartupCubit((stage) async {
        stages.add(stage);
        if (stage == StartupStage.hands && fail) throw StateError('hands');
      });
      await boot.start();
      expect(boot.state.status, StartupStatus.failed);
      expect(boot.state.stage, StartupStage.hands);
      expect(boot.state.error, contains('hands'));
      fail = false;
      await boot.start();
      expect(boot.state.ready, true);
      expect(stages, [
        StartupStage.catalog,
        StartupStage.hands,
        ...StartupStage.values.skip(1),
      ]);
      await boot.close();
    },
  );
  test('concurrent retry cannot create a second initialization', () async {
    final gate = Completer<void>();
    final stages = <StartupStage>[];
    final boot = StartupCubit((stage) async {
      stages.add(stage);
      if (stage == StartupStage.catalog) await gate.future;
    });
    final first = boot.start();
    await boot.start();
    expect(stages, [StartupStage.catalog]);
    gate.complete();
    await first;
    expect(stages, StartupStage.values);
    await boot.close();
  });
  for (final failure in [false, true]) {
    test(
      'close during await prevents later work, ready and errors ($failure)',
      () async {
        final gate = Completer<void>();
        final stages = <StartupStage>[];
        final boot = StartupCubit((stage) async {
          stages.add(stage);
          await gate.future;
        });
        final first = boot.start();
        await boot.close();
        if (failure) {
          gate.completeError(StateError('late'));
        } else {
          gate.complete();
        }
        await first;
        expect(stages, [StartupStage.catalog]);
        expect(boot.state.ready, false);
        await boot.start();
        expect(stages, [StartupStage.catalog]);
      },
    );
  }
}
