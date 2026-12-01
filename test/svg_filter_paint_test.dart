import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/svg_paint.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/export_timeline.dart';
import 'package:mbsketch/core/media/export_service.dart';
import 'package:archive/archive.dart';

const shadow = '''<filter id="shadow" x="-1" y="-1" width="3" height="3">
<feGaussianBlur in="SourceAlpha" stdDeviation="2" result="blur"/>
<feOffset in="blur" dx="7" dy="9" result="offset"/>
<feComponentTransfer in="offset" result="shadow"><feFuncA type="linear" slope="0.17"/></feComponentTransfer>
<feMerge><feMergeNode in="shadow"/><feMergeNode in="SourceGraphic"/></feMerge></filter>''';

Future<Uint8List> pixels(ui.Picture picture, int w, int h) async {
  final image = await picture.toImage(w, h);
  try {
    return (await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba))!
        .buffer
        .asUint8List();
  } finally {
    image.dispose();
  }
}

List<int> at(Uint8List p, int w, int x, int y) =>
    p.sublist((y * w + x) * 4, (y * w + x) * 4 + 4);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('root filters keep viewBox-only size and nonzero origin', () async {
    final picture = await SvgPaint(
      '''<svg viewBox="10 20 100 100" filter="url(#shadow)"><defs>$shadow</defs>
<rect x="30" y="40" width="30" height="30" fill="#f8f4e8"/></svg>''',
      {},
    ).load();
    addTearDown(picture.picture.dispose);
    expect(picture.size, const ui.Size(100, 100));
    final p = await pixels(picture.picture, 100, 100);
    expect(at(p, 100, 30, 30), [248, 244, 232, 255]);
    expect(at(p, 100, 5, 5).last, 0);
    expect(at(p, 100, 40, 54).last, inInclusiveRange(40, 44));
  });
  test('filter alpha intercept and percentage geometry retain viewport coordinates', () async {
    final picture = await SvgPaint(
      '''<svg width="200" height="200" viewBox="0 0 100 100"><defs>
<filter id="a" filterUnits="userSpaceOnUse" x="0" y="0" width="100" height="100">
<feComponentTransfer in="SourceAlpha"><feFuncA type="linear" slope="0" intercept="0.25"/></feComponentTransfer>
<feMerge><feMergeNode/><feMergeNode in="SourceGraphic"/></feMerge></filter></defs>
<rect width="50%" height="50%" fill="#f8f4e8" filter="url(#a)"/></svg>''',
      {},
    ).load();
    addTearDown(picture.picture.dispose);
    expect(picture.size, const ui.Size(200, 200));
    final p = await pixels(picture.picture, 200, 200);
    expect(at(p, 200, 50, 50), [248, 244, 232, 255]);
    expect(at(p, 200, 150, 150), [0, 0, 0, 64]);
  });
  test('CSS cascade preserves use inheritance, opacity, intentional black and accent colors', () async {
    final picture = await SvgPaint('''<svg width="100" height="100" fill="red">
<defs><rect id="tile" width="10" height="10"/></defs>
<style>.outline{fill:none!important;stroke:#22292d} .blue{fill:#dceff5}</style>
<use href="#tile" fill="#000000"/>
<use href="#tile" x="20" class="blue"/>
<use href="#tile" x="40" style="fill:#fff0ac"/>
<use href="#tile" x="60" fill="#f3caca"/>
<rect x="20" width="10" height="10" class="outline" style="fill:black"/>
<g opacity="0.17"><rect y="20" width="20" height="20" fill="#f8f4e8"/></g>
</svg>''', {}).load();
    addTearDown(picture.picture.dispose);
    final p = await pixels(picture.picture, 100, 100);
    expect(at(p, 100, 5, 5), [0, 0, 0, 255]);
    expect(at(p, 100, 25, 5), [220, 239, 245, 255]);
    expect(at(p, 100, 45, 5), [255, 240, 172, 255]);
    expect(at(p, 100, 65, 5), [243, 202, 202, 255]);
    expect(at(p, 100, 10, 30).last, inInclusiveRange(42, 44));
  });
  test(
    'unresolved literal colors preserve available paint and emit warnings',
    () async {
      final warnings = <String>{};
      final picture = await SvgPaint(
        '''<svg width="100" height="100" fill="#f8f4e8">
<rect width="30" height="30" style="fill:var(--missing)"/>
<rect x="40" width="30" height="30" fill="yellow" style="fill:rgb(broken)"/></svg>''',
        warnings,
      ).load();
      addTearDown(picture.picture.dispose);
      final p = await pixels(picture.picture, 100, 100);
      expect(at(p, 100, 10, 10), [248, 244, 232, 255]);
      expect(at(p, 100, 50, 10), [255, 255, 0, 255]);
      expect(warnings.length, 2);
    },
  );
  test(
    'transformed filtered groups retain inherited paint and group opacity',
    () async {
      final picture = await SvgPaint(
        '''<svg width="200" height="200" viewBox="0 0 100 100">
<defs>$shadow</defs><g fill="#f8f4e8" transform="translate(10 10)" opacity="0.5">
<g filter="url(#shadow)"><rect x="10" y="10" width="20" height="20"/><rect x="20" y="10" width="20" height="20"/></g></g></svg>''',
        {},
      ).load();
      addTearDown(picture.picture.dispose);
      final p = await pixels(picture.picture, 200, 200);
      expect(at(p, 200, 50, 50).last, inInclusiveRange(127, 128));
      expect(at(p, 200, 70, 50).last, inInclusiveRange(127, 128));
      expect(at(p, 200, 70, 50).first, greaterThan(245));
      expect(at(p, 200, 5, 5).last, 0);
    },
  );
  test(
    'implicit inputs, user-space filter region and merge order are respected',
    () async {
      final picture = await SvgPaint(
        '''<svg width="100" height="100"><defs>
<filter id="s" filterUnits="userSpaceOnUse"><feOffset in="SourceAlpha" dx="10"/>
<feComponentTransfer><feFuncA type="linear" slope="0.5"/></feComponentTransfer>
<feMerge><feMergeNode/><feMergeNode in="SourceGraphic"/></feMerge></filter></defs>
<rect x="20" y="20" width="30" height="30" fill="red" filter="url(#s)"/></svg>''',
        {},
      ).load();
      addTearDown(picture.picture.dispose);
      final p = await pixels(picture.picture, 100, 100);
      expect(at(p, 100, 40, 30), [255, 0, 0, 255]);
      expect(at(p, 100, 55, 30), [0, 0, 0, 128]);
    },
  );
  test(
    'CSS outline stays unfilled and leaves original presentation fill visible',
    () async {
      const svg = '''<svg width="100" height="100"><style>.ink{fill:none;stroke:#22292d;stroke-width:4}</style>
<rect width="80" height="80" x="10" y="10" fill="#f8f4e8"/>
<rect width="80" height="80" x="10" y="10" class="ink"/></svg>''';
      final picture = await SvgPaint(svg, {}).load();
      addTearDown(picture.picture.dispose);
      final data = await pixels(picture.picture, 100, 100);
      expect(at(data, 100, 50, 50), [248, 244, 232, 255]);
      expect(at(data, 100, 10, 50), [34, 41, 45, 255]);
      expect(at(data, 100, 0, 0).last, 0);
    },
  );
  test('filter graph paints alpha shadow behind SourceGraphic without bounds clipping', () async {
    final picture = await SvgPaint(
      '''<svg width="100" height="100"><defs>$shadow</defs>
<rect x="20" y="20" width="40" height="40" fill="#f8f4e8" filter="url(#shadow)"/></svg>''',
      {},
    ).load();
    addTearDown(picture.picture.dispose);
    final data = await pixels(picture.picture, 100, 100);
    expect(at(data, 100, 40, 40), [248, 244, 232, 255]);
    expect(at(data, 100, 50, 64).last, inInclusiveRange(40, 44));
    expect(at(data, 100, 50, 64).take(3), [0, 0, 0]);
    expect(at(data, 100, 0, 0).last, 0);
  });
  test(
    'unsupported primitive preserves inline color and reports its name',
    () async {
      final warnings = <String>{};
      final picture = await SvgPaint(
        '''<svg width="100" height="100"><defs><filter id="bad"><feDisplacementMap/></filter></defs>
<rect x="10" y="10" width="80" height="80" style="fill:#f8f4e8;stroke:#22292d;opacity:0.17;filter:url(#bad)"/></svg>''',
        warnings,
      ).load();
      addTearDown(picture.picture.dispose);
      final data = await pixels(picture.picture, 100, 100);
      expect(at(data, 100, 50, 50).last, inInclusiveRange(42, 44));
      expect(at(data, 100, 50, 50).first, greaterThan(240));
      expect(
        warnings,
        contains(
          'Unsupported SVG filter primitive: feDisplacementMap. The effect was skipped and SourceGraphic was preserved.',
        ),
      );
    },
  );
  for (final name in ['hook_02_enter_action', 'hook_03_behind_command']) {
    test(
      '$name preserves colors, transparency, source and drawing timing on reload',
      () async {
        final source = File('test/fixtures/svg_filters/$name.svg')
            .readAsStringSync();
        final store = ArtworkStore();
        addTearDown(store.dispose);
        final graphic = Graphic(svg: source);
        final art = await store.load(graphic);
        final restored = Graphic.fromJson(graphic.toJson());
        final secondStore = ArtworkStore();
        addTearDown(secondStore.dispose);
        final reloaded = await secondStore.load(restored);
        expect(restored.svg, source);
        expect(art.strokeLengths, reloaded.strokeLengths);
        final originalLengths = <double>[];
        SvgContours.parse(source, onStrokeLengths: originalLengths.addAll);
        expect(art.strokeLengths, originalLengths);
        final w = art.size.width.ceil(), h = art.size.height.ceil();
        final data = await pixels(art.picture, w, h);
        expect(await pixels(reloaded.picture, w, h), data);
        var light = 0, transparent = 0, shadowPixels = 0;
        for (var i = 0; i < data.length; i += 4) {
          if (data[i] == 248 &&
              data[i + 1] == 244 &&
              data[i + 2] == 232 &&
              data[i + 3] == 255) {
            light++;
          }
          if (data[i + 3] == 0) transparent++;
          if (data[i] == 0 &&
              data[i + 1] == 0 &&
              data[i + 2] == 0 &&
              data[i + 3] > 0 &&
              data[i + 3] < 45) {
            shadowPixels++;
          }
        }
        expect(light, greaterThan(5000));
        expect(transparent, greaterThan(1000));
        expect(shadowPixels, greaterThan(100));
        if (name == 'hook_03_behind_command') {
          for (final rgb in [
            [231, 241, 248],
            [255, 240, 186],
            [242, 206, 203],
          ]) {
            // Exact source accent colors must survive CSS resolution and filters.
            expect(
              [
                for (var i = 0; i < data.length; i += 4)
                  if (data[i] == rgb[0] &&
                      data[i + 1] == rgb[1] &&
                      data[i + 2] == rgb[2])
                    i,
              ].length,
              greaterThan(100),
            );
          }
        }
        // Optional local visual evidence; never updates a checked-in golden.
        if (Platform.environment['SVG_FILTER_EVIDENCE'] != null) {
          final image = await art.picture.toImage(w, h);
          File('/tmp/$name-fixed.png').writeAsBytesSync(
            (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer
                .asUint8List(),
          );
          image.dispose();
        }
      },
    );
  }
  test('filtered SVGs retain transparent pixels through preview, PNG export and project reimport', () async {
    final store = ArtworkStore();
    addTearDown(store.dispose);
    final project = DoodleProject(
      settings: const ProjectSettings(
        hand: 4,
        videoWidth: 300,
        videoHeight: 350,
        transition: Transition.none,
        boardBackground: BoardBackground.transparent,
      ),
      scenes: [
        Scene(
          graphics: [
            Graphic(
              svg: File('test/fixtures/svg_filters/hook_02_enter_action.svg')
                  .readAsStringSync(),
              width: 281.06281,
              height: 321.39801,
              duration: 0.1,
            ),
          ],
        ),
      ],
    );
    final restored = DoodleProject.decode(project.encode());
    expect(
      restored.scenes.first.graphics.first.svg,
      project.scenes.first.graphics.first.svg,
    );
    final plan = await ProjectPlan.build(restored, store);
    final renderer = DoodleRenderer(store);
    final sample = exportSamples(plan).last;
    final preview = await renderer.frame(plan, sample.time, hideHand: true);
    addTearDown(preview.dispose);
    final expected = (await preview.toByteData(
      format: ui.ImageByteFormat.rawStraightRgba,
    ))!.buffer.asUint8List();
    final archive = ZipDecoder().decodeBytes(
      await ExportService().pngSequence(plan, renderer, (_) {}),
    );
    final codec = await ui.instantiateImageCodec(archive.files.last.content);
    addTearDown(codec.dispose);
    final png = (await codec.getNextFrame()).image;
    addTearDown(png.dispose);
    expect(
      (await png.toByteData(format: ui.ImageByteFormat.rawStraightRgba))!.buffer
          .asUint8List(),
      expected,
    );
    expect(expected.where((v) => v == 0).length, greaterThan(1000));
  });
}
