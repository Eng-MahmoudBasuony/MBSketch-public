import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/rendering/svg_contours.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'ellipse animation follows WPF flattened geometry and explicit length',
    () {
      final fixtures = jsonDecode(
        File('tool/reference_svg/primitive-cases.json').readAsStringSync(),
      ) as List;
      final captured = jsonDecode(
        File(
          'tool/reference_svg/evidence/windows-34647311959/wpf-primitives.json',
        ).readAsStringSync(),
      );
      for (final item in fixtures.where(
        (r) => r['id'].contains('circle') || r['id'].contains('ellipse'),
      )) {
        final row = (captured['cases'] as List).singleWhere(
          (r) => r['id'] == item['id'],
        );
        final figure = row['figures'].single;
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
        expected.close();
        final timing = <double>[];
        final actual = SvgContours.parse(
          item['svg'],
          onStrokeLengths: timing.addAll,
        ).$1.single.computeMetrics().single;
        final reference = expected.computeMetrics().single;
        expect(timing.single, closeTo(length, 0.0001), reason: item['id']);
        for (var i = 0; i <= 100; i++) {
          final error =
              (actual.getTangentForOffset(actual.length * i / 100)!.position -
                      reference
                          .getTangentForOffset(reference.length * i / 100)!
                          .position)
                  .distance;
          expect(error, lessThan(0.0001), reason: '${item['id']} sample $i');
        }
      }
    },
  );
}
