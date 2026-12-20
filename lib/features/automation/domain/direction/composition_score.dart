import 'dart:ui';

import '../../../../core/document/domain/board_action.dart';
import '../../../../core/document/domain/project.dart';
import '../../../../core/rendering/stroke_route.dart';

/// Distances use board units. Before guide expansion, non-connector objects
/// are represented by their centers, so travel is an estimate.
final class CompositionScore {
  const CompositionScore(this.bends, this.travel, this.length, this.imbalance);
  final int bends;
  final double travel, length, imbalance;

  factory CompositionScore.measure(Scene scene, Size canvas) {
    final strokes = <PenStroke>[];
    var bends = 0;
    var length = 0.0;
    var center = Offset.zero;
    var count = 0;
    for (final (i, g) in scene.graphics.indexed) {
      final raw = g.sourceJson['FlutterConnection']?['resolvedPath'] as List?;
      if (raw == null) {
        center += g.rect.center;
        count++;
      }
      if (g.preDrawn) continue;
      final points = raw == null
          ? [g.rect.center]
          : [
              for (final p in raw)
                Offset((p[0] as num).toDouble(), (p[1] as num).toDouble()),
            ];
      var distance = 0.0;
      for (var k = 1; k < points.length; k++) {
        distance += (points[k] - points[k - 1]).distance;
      }
      if (points.length > 2) bends += points.length - 2;
      length += distance;
      strokes.add(PenStroke(i + 1, points.first, points.last, distance, false));
    }
    final offset = count == 0
        ? 0.0
        : (center / count.toDouble() - canvas.center(Offset.zero)).distance;
    return CompositionScore(bends, penTravel(strokes), length, offset);
  }

  // A right angle costs 8% of the board diagonal. Prefer pen-up savings
  // over shortening visible ink. Equal scores retain the earlier layout.
  double cost(Size canvas) =>
      bends * .08 * canvas.bottomRight(Offset.zero).distance +
      travel +
      .5 * length +
      .25 * imbalance;

  Map<String, Object> report(Size canvas) => {
    'bends': bends,
    'estimatedTravel': travel,
    'inkLength': length,
    'centerOffset': imbalance,
    'cost': cost(canvas),
  };
}
