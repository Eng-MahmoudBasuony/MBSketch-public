import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/svg_wpf_joins.dart';
import 'package:vector_graphics_compiler/vector_graphics_compiler.dart' as parser;

const examples = <String, List<double>>{
  'scale(2 3)': [2, 0, 0, 3, 0, 0],
  'rotate(90)': [0, 1, -1, 0, 0, 0],
  'rotate(90 20 30)': [0, 1, -1, 0, 50, 10],
  'skewX(45)': [1, 0, 1, 1, 0, 0],
  'skewY(-45)': [1, -1, 0, 1, 0, 0],
  'translate(10 20) scale(2 3) rotate(90)': [0, 3, -2, 0, 10, 20],
  'matrix(1 .2 .3 1 10 20) scale(2 -1)': [2, .4, -.3, -1, 10, 20],
};
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('invalid or singular named transforms retain existing fallback', () {
    for (final t in [
      'scale(0)',
      'scale(1 2 3)',
      'rotate(20 10)',
      'skewX(90)',
      'skewY(270)',
      'translate(NaN)',
      'scale(2) junk',
      'rotate(20) unknown(3)',
    ]) {
      final source =
          '<svg><path transform="$t" d="M0 0L20 10L30 0" '
          'fill="none" stroke="black" stroke-width="2" stroke-linecap="butt" '
          'stroke-linejoin="miter" stroke-miterlimit="1"/></svg>';
      expect(resolveWpfStraightJoins(source), source, reason: t);
    }
  });
  test(
    'SVG named transforms use degrees, pivot and ordered multiplication',
    () {
      for (final e in examples.entries) {
        final m = parser.parseTransform(e.key)!;
        final actual = [m.a, m.b, m.c, m.d, m.e, m.f];
        for (var i = 0; i < 6; i++) {
          expect(actual[i], closeTo(e.value[i], 1e-12), reason: '${e.key}: $i');
        }
      }
    },
  );
  test('named transforms preserve picture and timing of equivalent matrices', () async {
    final store = ArtworkStore();
    try {
      for (final e in examples.entries) {
        for (final fillOnly in [false, true]) {
          String source(String t) =>
              '<svg width="400" height="400"><path transform="$t" d="M30 90L80 20L80 20L95 95" ${fillOnly ? 'fill="#f08020"' : 'fill="none" stroke="#804020" stroke-width="12" stroke-linecap="round" stroke-linejoin="miter" stroke-miterlimit="1"'}/></svg>';
          final a = await store.load(Graphic(svg: source(e.key)));
          final b = await store.load(
            Graphic(svg: source('matrix(${e.value.join(' ')})')),
          );
          expect(a.size.width, closeTo(b.size.width, 1e-5));
          expect(a.size.height, closeTo(b.size.height, 1e-5));
          expect(a.strokeLengths.length, b.strokeLengths.length);
          for (var i = 0; i < a.strokeLengths.length; i++) {
            expect(a.strokeLengths[i], closeTo(b.strokeLengths[i], 1e-5));
          }
          Future<List<int>> pixels(Artwork art) async {
            final r = PictureRecorder();
            Canvas(r)
              ..scale(2)
              ..drawPicture(art.picture);
            final p = r.endRecording();
            final im = await p.toImage(600, 600);
            final bytes = (await im.toByteData())!.buffer
                .asUint8List()
                .toList();
            im.dispose();
            p.dispose();
            return bytes;
          }

          expect(
            await pixels(a),
            await pixels(b),
            reason: '${e.key}, fill=$fillOnly',
          );
        }
      }
    } finally {
      await store.dispose();
    }
  });
}
