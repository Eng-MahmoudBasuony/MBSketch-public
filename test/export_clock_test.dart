import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/export_clock.dart';

void main() {
  test(
    'legacy midpoint-even scene/transition rounding remains independent',
    () {
      final clock = ExportClock(const [
        ExportClockInput(.05, .05, null),
        ExportClockInput(.05, .05, null),
      ], 30);
      expect(clock.scenes.map((s) => s.contentFrames), [2, 2]);
      expect(clock.scenes.map((s) => s.transitionFrames), [2, 2]);
      expect(clock.frameCount, 23);
      expect(clock.scenes.every((s) => !s.continuousNarration), true);
    },
  );
  test(
    'single eligible narration scene retains its full final sample frame',
    () {
      final clock = ExportClock(const [ExportClockInput(.05, 0, 'voice')], 30);
      expect(clock.scenes.single.contentFrames, 2);
      expect(clock.scenes.single.narrationStart, 0);
    },
  );
  test(
    'group changes and incoming transitions begin independent bounded runs',
    () {
      final clock = ExportClock(const [
        ExportClockInput(.051, 0, 'one'),
        ExportClockInput(.051, 0, 'one'),
        ExportClockInput(.051, .05, 'one'),
        ExportClockInput(.051, 0, 'two'),
        ExportClockInput(.051, 0, null),
      ], 30);
      expect(clock.scenes.map((s) => s.contentFrames), [2, 2, 2, 2, 2]);
      expect(clock.scenes[1].narrationStart, closeTo(.051, 1e-12));
      expect(clock.scenes[2].narrationStart, 6 / 30);
      expect(clock.scenes[3].narrationStart, 8 / 30);
      expect(clock.scenes.last.continuousNarration, false);
    },
  );
  test('sub-frame narration scenes keep explicit legacy fallback instead of running audio ahead', () {
    final clock = ExportClock(
      List.filled(40, const ExportClockInput(.001, 0, 'voice')),
      30,
    );
    expect(clock.scenes.every((s) => !s.continuousNarration), true);
    expect(clock.scenes.map((s) => s.contentFrames).toSet(), {1});
    expect(clock.scenes.last.narrationStart, 39 / 30);
    expect(clock.frameCount, 55);
  });
  test('cumulative boundaries stay within one half frame over a long run at each supported rate', () {
    for (final fps in [24.0, 25.0, 29.97, 30.0, 50.0, 60.0]) {
      final clock = ExportClock(
        List.filled(200, const ExportClockInput(.157, 0, 'voice')),
        fps,
      );
      for (final row in clock.scenes.take(199)) {
        expect(
          (row.contentStartFrame / fps - row.narrationStart).abs(),
          lessThanOrEqualTo(.5 / fps + 1e-9),
        );
      }
      expect(
        clock.scenes.last.endFrame / fps,
        greaterThanOrEqualTo(200 * .157 - 1e-9),
      );
      expect(
        clock.scenes.last.endFrame / fps,
        lessThan(200 * .157 + 1 / fps + 1e-9),
      );
    }
  });
  test('invalid frame clocks fail before frame allocation', () {
    for (final fps in [0.0, -1.0, double.nan, double.infinity]) {
      expect(() => ExportClock(const [], fps), throwsArgumentError);
    }
    expect(
      () => ExportClock(const [ExportClockInput(-1, 0, null)], 30),
      throwsArgumentError,
    );
  });
}
