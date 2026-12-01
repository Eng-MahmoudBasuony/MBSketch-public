import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'primitive stroke envelopes do not alter contours or timing lengths',
    () {
      final cases = jsonDecode(
        File('tool/reference_svg/primitive-cases.json').readAsStringSync(),
      ) as List;
      for (final item in cases) {
        final thin = <double>[], thick = <double>[];
        final svg = item['svg'] as String;
        final a = SvgContours.parse(svg, onStrokeLengths: thick.addAll);
        final b = SvgContours.parse(
          svg.replaceFirst('stroke-width="12"', 'stroke-width="1"'),
          onStrokeLengths: thin.addAll,
        );
        expect(thick, thin, reason: item['id'] as String);
        expect(a.$1.map((p) => p.getBounds()), b.$1.map((p) => p.getBounds()));
      }
    },
  );
  test('dashed curves use shared bounds and preserve full timing for every cap and offset', () async {
    final store = ArtworkStore();
    addTearDown(store.dispose);
    for (final cap in ['butt', 'round', 'square']) {
      for (final offset in [-7, 0, 13]) {
        final svg =
            '<svg xmlns="http://www.w3.org/2000/svg" width="400" height="300"><path d="M30 90C30 10 100 10 100 90L130 20" fill="none" stroke="black" stroke-width="12" stroke-linecap="$cap" stroke-dasharray="9 5 3" stroke-dashoffset="$offset"/></svg>';
        final dashed = await store.load(Graphic(svg: svg));
        final timing = <double>[];
        Rect? bounds;
        SvgContours.parse(svg, onBounds: (_, p) => bounds = p);
        final baseline = SvgContours.parse(
          svg.replaceFirst(
            'stroke-dasharray="9 5 3"',
            'stroke-dasharray="none"',
          ),
          onStrokeLengths: timing.addAll,
        );
        expect(dashed.size, bounds!.size);
        expect(dashed.size.width, lessThan(400));
        expect(dashed.size.height, lessThan(300));
        expect(dashed.warnings, isEmpty);
        expect(dashed.strokeLengths, timing);
        final actual = dashed.paths.expand((p) => p.computeMetrics()).toList();
        final original = baseline.$1.expand((p) => p.computeMetrics()).toList();
        expect(actual.length, original.length);
        for (var i = 0; i < actual.length; i++) {
          for (var j = 0; j <= 10; j++) {
            final a =
                actual[i]
                    .getTangentForOffset(actual[i].length * j / 10)!
                    .position +
                bounds!.topLeft;
            final b = original[i]
                .getTangentForOffset(original[i].length * j / 10)!
                .position;
            expect((a - b).distance, lessThan(.0001));
          }
        }
      }
    }
  });
  test('zero dash intervals retain viewport fallback', () async {
    final store = ArtworkStore();
    addTearDown(store.dispose);
    final art = await store.load(
      Graphic(
        svg: '<svg xmlns="http://www.w3.org/2000/svg" width="400" height="300"><path d="M30 90C30 10 100 10 100 90" fill="none" stroke="black" stroke-dasharray="9 0 3"/></svg>',
      ),
    );
    expect(art.size, const Size(400, 300));
    expect(art.warnings, contains(contains('viewport bounds retained')));
  });
}
