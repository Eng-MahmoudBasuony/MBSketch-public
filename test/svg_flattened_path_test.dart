import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/rendering/svg_contours.dart';
import 'package:mbsketch/core/rendering/svg_flattened_path.dart';
import 'package:vector_math/vector_math_64.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('cubic animation follows captured WPF points and explicit timing', () {
    final capture = jsonDecode(
      File('tool/reference_svg/evidence/windows-34555993965/wpf.json')
          .readAsStringSync(),
    );
    final fixtures = jsonDecode(
      File('tool/reference_svg/cases.json').readAsStringSync(),
    ) as List;
    for (final item in fixtures.where(
      (r) => (r['id'] as String).startsWith('curve-'),
    )) {
      final row = (capture['cases'] as List).singleWhere(
        (r) => r['id'] == item['id'],
      );
      final figure = row['figures'][0];
      final points = <Offset>[
        Offset(
          (figure['start'][0] as num).toDouble(),
          (figure['start'][1] as num).toDouble(),
        ),
        for (final segment in figure['segments'])
          for (final p in segment)
            Offset((p[0] as num).toDouble(), (p[1] as num).toDouble()),
      ];
      final expected = Path()..moveTo(points.first.dx, points.first.dy);
      var length = 0.0;
      for (var i = 1; i < points.length; i++) {
        expected.lineTo(points[i].dx, points[i].dy);
        length += (points[i] - points[i - 1]).distance;
      }
      final timing = <double>[];
      final actual = SvgContours.parse(
        item['svg'],
        onStrokeLengths: timing.addAll,
      ).$1.single.computeMetrics().single;
      final reference = expected.computeMetrics().single;
      expect(timing.single, closeTo(length, 1e-9));
      expect(actual.length, reference.length);
      for (var i = 0; i <= 100; i++) {
        expect(
          actual.getTangentForOffset(actual.length * i / 100)!.position,
          reference.getTangentForOffset(reference.length * i / 100)!.position,
        );
      }
    }
  });
  test('relative smooth cubics preserve reflected controls and endpoints', () {
    final matrix = Matrix4.identity()..scaleByDouble(-2, 3, 1, 1);
    final relative = svgFlattenedPath(
      'M5 7 c0 10 10 10 10 0 s10 -10 10 0',
      matrix,
    )!;
    final absolute = svgFlattenedPath(
      'M5 7 C5 17 15 17 15 7 C15 -3 25 -3 25 7',
      matrix,
    )!;
    expect(relative.$2, absolute.$2);
    final a = relative.$1.computeMetrics().single;
    final b = absolute.$1.computeMetrics().single;
    for (var i = 0; i <= 100; i++) {
      expect(
        a.getTangentForOffset(a.length * i / 100)!.position,
        b.getTangentForOffset(b.length * i / 100)!.position,
      );
    }
    expect(a.getTangentForOffset(a.length)!.position, const Offset(-50, 21));
  });
  test(
    'closing edge remains geometry only and separate contours remain separate',
    () {
      final m = Matrix4.identity();
      final open = svgFlattenedPath('M0 0 C0 20 20 20 20 0', m)!;
      final closed = svgFlattenedPath(
        'M0 0 C0 20 20 20 20 0 Z M50 50 L60 50',
        m,
      )!;
      expect(closed.$2.first, open.$2.single);
      expect(closed.$2.last, 10);
      expect(closed.$1.computeMetrics().length, 2);
      expect(closed.$1.computeMetrics().first.isClosed, isTrue);
      expect(
        closed.$1.computeMetrics().first.length,
        closeTo(open.$1.computeMetrics().single.length + 20, 1e-4),
      );
    },
  );
  test('existing straight paths retain fallback', () {
    for (final data in ['M0 0 L10 10']) {
      expect(svgFlattenedPath(data, Matrix4.identity()), isNull);
    }
  });
}
