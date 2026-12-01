import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/timeline.dart';

void main() {
  test('equal start times retain source ordering even in a large plan', () {
    final moves = List.generate(
      80,
      (i) => CameraMove(
        start: 1,
        end: 3,
        fromZoom: 1 + i / 10,
        toZoom: 1 + i / 10,
      ),
    );
    final timeline = CameraTimeline(moves);
    expect(timeline.resolve(const Size(960, 540), .999).scale, 1);
    expect(timeline.resolve(const Size(960, 540), 1).scale, 8.9);
    expect(timeline.resolve(const Size(960, 540), 8).scale, 8.9);
  });
  test(
    'compiled lookup matches source last-started traversal across frames',
    () {
      final moves = [
        CameraMove(start: 3, end: 5, fromZoom: 2, toZoom: 4),
        CameraMove(start: 1, end: 2, fromZoom: 1, toZoom: 2),
        CameraMove(start: 4, end: 6, fromZoom: 4, toZoom: 3),
      ];
      final timeline = CameraTimeline(moves);
      final ordered = [moves[1], moves[0], moves[2]];
      for (var frame = 0; frame <= 240; frame++) {
        final t = frame / 30;
        CameraMove? active;
        for (final move in ordered) {
          if (t >= move.start) {
            active = move;
          } else {
            break;
          }
        }
        final expected = active == null
            ? const CameraState(1, Offset.zero)
            : resolveCamera(Scene(cameras: [active]), const Size(960, 540), t);
        final result = timeline.resolve(const Size(960, 540), t);
        expect(result.scale, expected.scale, reason: 'frame $frame');
        expect(result.translate, expected.translate, reason: 'frame $frame');
      }
    },
  );
}
