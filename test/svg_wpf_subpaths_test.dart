import 'dart:ui';

import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xml/xml.dart';
import 'package:mbsketch/core/rendering/svg_wpf_joins.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/document/domain/project.dart';

String svg(String d, {String cap = 'round'}) =>
    '<svg width="320" height="200"><path d="$d" fill="none" '
    'stroke="black" stroke-opacity="0.5" stroke-width="12" '
    'stroke-linejoin="miter" stroke-miterlimit="1" stroke-linecap="$cap"/></svg>';
String data(String source) =>
    XmlDocument.parse(source).findAllElements('path').single.getAttribute('d')!;
Future<List<int>> pixels(String source) async {
  final info = await vg.loadPicture(SvgStringLoader(source), null);
  final r = PictureRecorder();
  Canvas(r).drawPicture(info.picture);
  final p = r.endRecording();
  final image = await p.toImage(320, 200);
  final result = (await image.toByteData())!.buffer.asUint8List().toList();
  image.dispose();
  p.dispose();
  info.picture.dispose();
  return result;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const a = 'M30 90L80 20L95 95';
  const b = 'M190 90L240 20L255 95Z';
  test(
    'separate open and closed subpaths reuse verified independent outlines',
    () async {
      for (final cap in ['butt', 'round', 'square']) {
        final source = svg('$a $b', cap: cap);
        final corrected = resolveWpfStraightJoins(source);
        expect(corrected, isNot(source));
        expect(
          data(corrected),
          data(resolveWpfStraightJoins(svg(a, cap: cap))) +
              data(resolveWpfStraightJoins(svg(b, cap: cap))),
        );
        final bytes = await pixels(corrected);
        // The gap must stay transparent: no connector between contours.
        for (var y = 0; y < 200; y++) {
          expect(bytes[(y * 320 + 150) * 4 + 3], 0);
        }
        final lengths = <double>[];
        SvgContours.parse(source, onStrokeLengths: lengths.addAll);
        final store = ArtworkStore();
        try {
          final graphic = Graphic(svg: source);
          final art = await store.load(graphic);
          expect(art.strokeLengths, lengths);
          expect(graphic.svg, source);
        } finally {
          await store.dispose();
        }
      }
    },
  );
  test('overlapping subpaths retain single stroke opacity', () async {
    final once = await pixels(resolveWpfStraightJoins(svg(a)));
    final twice = await pixels(resolveWpfStraightJoins(svg('$a $a')));
    expect(twice, once);
    expect(once.whereIndexedAlphaMax(), lessThanOrEqualTo(128));
    final overlap = await pixels(
      resolveWpfStraightJoins(svg('$a M32 90L82 20L97 95')),
    );
    expect(overlap.whereIndexedAlphaMax(), lessThanOrEqualTo(128));
    expect(overlap.whereIndexedAlphaMax(), greaterThanOrEqualTo(127));
  });
  test('unsupported subpath retains whole original path atomically', () {
    for (final tail in [
      'M180 20',
      'M180 20L200 30',
      'M180 20Q200 30 220 50',
      'M180 20L200 20L180 20',
    ]) {
      final source = svg('$a $tail');
      expect(resolveWpfStraightJoins(source), source);
    }
  });
}

extension on List<int> {
  int whereIndexedAlphaMax() {
    var result = 0;
    for (var i = 3; i < length; i += 4) {
      if (this[i] > result) result = this[i];
    }
    return result;
  }
}
