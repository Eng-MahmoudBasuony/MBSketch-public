import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/timeline.dart';

void main() {
  test(
    'Flutter camera transforms match independently executed original C#',
    () {
      final fixture = jsonDecode(
        File('test/reference/camera_math.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      expect(
        sha256
            .convert(
              File('tool/reference_camera/original/CameraTransformMath.cs')
                  .readAsBytesSync(),
            )
            .toString(),
        fixture['sourceSha256'],
      );
      final cases = fixture['cases'] as List;
      expect(cases.length, 640);
      for (final raw in cases) {
        final c = raw as Map<String, dynamic>;
        double n(String key) => (c[key] as num).toDouble();
        final fraction = n('fraction');
        final timeline = CameraTimeline([
          CameraMove(
            start: 1,
            end: 3,
            fromX: -25,
            fromY: 75,
            toX: 300,
            toY: 210,
            fromZoom: n('zoom'),
            toZoom: 1.5,
            ease: CameraEase.values[c['ease'] as int],
          ),
        ]);
        // Negative utility fractions clamp to the start transform; the scene-level
        // timeline intentionally returns identity before a movement starts.
        final state = timeline.resolve(
          Size(n('width'), n('height')),
          1 + 2 * fraction.clamp(0, 1),
        );
        expect(state.scale, closeTo(n('scale'), 1e-9), reason: '$c');
        expect(state.translate.dx, closeTo(n('x'), 1e-9), reason: '$c');
        expect(state.translate.dy, closeTo(n('y'), 1e-9), reason: '$c');
      }
    },
  );
}
