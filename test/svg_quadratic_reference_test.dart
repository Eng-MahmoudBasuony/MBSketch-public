import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/rendering/svg_contours.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'quadratic smooth relative and mixed contours follow Windows reference',
    () {
      final capture = jsonDecode(
        File('tool/reference_svg/evidence/windows-34611869420/wpf.json')
            .readAsStringSync(),
      );
      final fixtures = jsonDecode(
        File('tool/reference_svg/curve-cases.json').readAsStringSync(),
      ) as List;
      var count = 0;
      for (final item in fixtures) {
        final row = (capture['cases'] as List).singleWhere(
          (r) => r['id'] == item['id'],
        );
        final f = row['figures'][0];
        final expected = Path()
          ..moveTo(
            (f['start'][0] as num).toDouble(),
            (f['start'][1] as num).toDouble(),
          );
        for (final segment in f['segments']) {
          for (final p in segment) {
            expected.lineTo((p[0] as num).toDouble(), (p[1] as num).toDouble());
          }
        }
        final a = SvgContours.parse(item['svg']).$1.single
            .computeMetrics()
            .single;
        final b = expected.computeMetrics().single;
        expect(a.length, closeTo(b.length, .0001), reason: item['id']);
        for (var i = 0; i <= 100; i++) {
          expect(
            (a.getTangentForOffset(a.length * i / 100)!.position -
                    b.getTangentForOffset(b.length * i / 100)!.position)
                .distance,
            lessThan(.0001),
            reason: item['id'],
          );
        }
        count++;
      }
      expect(count, 14);
    },
  );
}
