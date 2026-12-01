import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/svg_path_bounds.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'important stylesheet visibility takes priority over normal inline values',
    () {
      final result = SvgContours.parse(
        '<svg width="100" height="100"><style>.hidden { display: none !important; }</style><rect class="hidden" style="display:block" width="10" height="10"/><rect x="20" width="10" height="10"/></svg>',
      );
      expect(result.$1.length, 1);
      expect(result.$1.single.getBounds().left, 20);
      expect(result.$2, isEmpty);
    },
  );
  test(
    'nested SVG viewports and symbol use apply their coordinate systems',
    () {
      final nested = SvgContours.parse(
        '<svg width="200" height="200"><svg x="20" y="30" width="40" height="20" viewBox="0 0 100 50"><path d="M0 0 L100 50"/></svg></svg>',
      );
      expect(
        nested.$1.single.getBounds(),
        const ui.Rect.fromLTRB(20, 30, 60, 50),
      );
      final symbol = SvgContours.parse(
        '<svg width="200" height="200"><defs><symbol id="s" viewBox="0 0 10 10"><rect width="10" height="10"/></symbol></defs><use href="#s" x="30" width="50" height="50"/></svg>',
      );
      expect(
        symbol.$1.single.getBounds(),
        const ui.Rect.fromLTWH(30, 0, 50, 50),
      );
    },
  );
  test(
    'tight cubic bounds exclude control-point whitespace after transforms',
    () {
      final b = svgPathBounds('M0 0 C0 100 100 100 100 0', Matrix4.identity())!;
      expect(b, const ui.Rect.fromLTRB(0, 0, 100, 75));
      final rotated = Matrix4.identity()..rotateZ(3.141592653589793 / 2);
      final r = svgPathBounds('M0 0 C0 100 100 100 100 0', rotated)!;
      expect(r.left, closeTo(-75, 1e-8));
      expect(r.bottom, closeTo(100, 1e-8));
    },
  );
  test(
    'moves do not inflate bounds and degenerate cubic derivatives are handled',
    () {
      expect(
        svgPathBounds('M999 999 M0 0 C10 0 20 0 30 0', Matrix4.identity()),
        const ui.Rect.fromLTRB(0, 0, 30, 0),
      );
    },
  );
  test('inline display whitespace and inherited visibility agree with SVG painting', () {
    final (paths, _) = SvgContours.parse('''<svg width="100" height="100">
   <g style="display: none"><rect width="10" height="10"/></g>
   <g visibility="hidden"><rect width="10" height="10"/><rect x="20" width="10" height="10" visibility="visible"/></g>
   <g opacity="0"><rect width="10" height="10"/></g></svg>''');
    expect(paths.length, 1);
    expect(paths.single.getBounds().left, 20);
  });
  test(
    'CSS classes, ids, inline specificity and use inherit presentation styles',
    () {
      final (paths, warnings) = SvgContours.parse(
        '''<svg width="100" height="100"><style>.hidden {display:none} #shown {display:block}</style>
  <defs><path id="line" d="M0 0 L10 0"/></defs><use href="#line" class="hidden"/>
  <rect class="hidden" id="shown" width="10" height="10"/><rect class="hidden" style="display: block" x="20" width="10" height="10"/></svg>''',
      );
      expect(paths.length, 2);
      expect(warnings, isEmpty);
    },
  );
  test(
    'unsupported masks keep the safe viewport and report unresolved fidelity',
    () async {
      final store = ArtworkStore();
      addTearDown(store.dispose);
      final a = await store.load(
        Graphic(
          svg: '<svg width="100" height="100"><defs><mask id="m"><rect width="100" height="100" fill="white"/></mask></defs><rect x="20" y="20" width="10" height="10" mask="url(#m)"/></svg>',
        ),
      );
      expect(a.size, const ui.Size(100, 100));
      expect(a.warnings, isNotEmpty);
    },
  );
  test('padded filled SVG fits drawing bounds while retaining original source', () async {
    const source =
        '<svg width="500" height="500"><path d="M100 150 L180 150 L180 190 L100 190 Z" fill="red"/></svg>';
    final store = ArtworkStore();
    addTearDown(store.dispose);
    final graphic = Graphic(svg: source);
    final a = await store.load(graphic);
    expect(a.size, const ui.Size(80, 40));
    expect(a.paths.single.getBounds(), const ui.Rect.fromLTWH(0, 0, 80, 40));
    expect(graphic.svg, source);
    final image = await a.picture.toImage(80, 40);
    final bytes = (await image.toByteData())!;
    expect(bytes.getUint8((20 * 80 + 40) * 4), 255);
    expect(bytes.getUint8((20 * 80 + 40) * 4 + 3), 255);
    image.dispose();
  });
  test(
    'original tall ellipse uses painted geometry rather than 500-unit document',
    () async {
      final store = ArtworkStore();
      addTearDown(store.dispose);
      final source = await rootBundle.loadString(
        'assets/library/shape-Ellipse-Vertical.svg',
      );
      final a = await store.load(Graphic(svg: source));
      expect(a.warnings, isEmpty);
      expect(a.size.width, closeTo(103, .01));
      expect(a.size.height, closeTo(203, .01));
    },
  );
}
