import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/local_trace_svg.dart';
import 'package:mbsketch/core/rendering/svg_paint.dart';
import 'package:xml/xml.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const ink =
      '<svg width="100" height="40"><path d="M10 10 L30 10 L30 30 L10 30 Z" fill="#000000"/></svg>';
  test('dense local colour islands are reduced; pen uses ink, not paper', () async {
    final color =
        '<svg xmlns="http://www.w3.org/2000/svg" width="100" height="40">'
        '<path d="M0 0 L100 0 L100 40 L0 40 Z" fill="#eeeeee"/>'
        '<path d="M10 10 L30 10 L30 30 L10 30 Z" fill="#c02020"/>'
        '${List.filled(1500, '<path d="M70 5 L71 5 L71 6 L70 6 Z" fill="#eeeeed"/>').join()}'
        '</svg>';
    final result = combineLocalTrace({'color': color, 'pen': ink});
    final doc = XmlDocument.parse(result);
    expect(
      doc.rootElement.childElements.where((e) => e.name.local == 'path').length,
      2,
    );
    expect(result, isNot(contains('<image')));
    final store = ArtworkStore();
    addTearDown(store.dispose);
    final artwork = await store.load(Graphic(svg: result));
    expect(artwork.isRaster, false);
    expect(artwork.metrics.length, 1);
    expect(
      artwork.paths.single.getBounds(),
      const Rect.fromLTWH(10, 10, 20, 20),
    );
    expect(artwork.size, const Size(100, 40));
    final rendered = await artwork.picture.toImage(100, 40);
    final rgba = (await rendered.toByteData(format: ImageByteFormat.rawRgba))!
        .buffer
        .asUint8List();
    expect(rgba.sublist((20 * 100 + 20) * 4, (20 * 100 + 20) * 4 + 4), [
      192,
      32,
      32,
      255,
    ]);
    expect(rgba.sublist((5 * 100 + 5) * 4, (5 * 100 + 5) * 4 + 4), [
      238,
      238,
      238,
      255,
    ]);
    rendered.dispose();
    // Ordinary imported art keeps its background and ink drawing contours.
    final normal = await store.load(
      Graphic(svg: color.replaceAll(RegExp('<path d="M70[^>]+/>'), '')),
    );
    expect(normal.metrics.length, 2);
    expect(localTracePenSource(ink), isNull);
  });
  test(
    'preview uses its cache while export still paints vector source',
    () async {
      final r = PictureRecorder();
      Canvas(r).drawColor(const Color(0xffff0000), BlendMode.src);
      final vector = r.endRecording();
      final c = PictureRecorder();
      Canvas(c).drawColor(const Color(0xff0000ff), BlendMode.src);
      final cachePicture = c.endRecording();
      final cache = await cachePicture.toImage(8, 8);
      cachePicture.dispose();
      final artwork = Artwork(vector, const Size(8, 8), [], [], preview: cache);
      addTearDown(artwork.dispose);
      final store = _FixedArtworkStore(artwork);
      final plan = await ProjectPlan.build(
        DoodleProject(
          settings: const ProjectSettings(showBrand: false, hand: 4),
          scenes: [
            Scene(
              graphics: [
                Graphic(svg: 'fixture', width: 8, height: 8, duration: 1),
              ],
            ),
          ],
        ),
        store,
      );
      final renderer = DoodleRenderer(store);
      final previewRecorder = PictureRecorder();
      renderer.paintScene(
        Canvas(previewRecorder),
        plan.project.settings,
        plan.segments.single.plan,
        1,
        editing: true,
        showHand: false,
      );
      final previewPicture = previewRecorder.endRecording();
      final preview = await previewPicture.toImage(8, 8);
      expect(
        (await preview.toByteData(format: ImageByteFormat.rawRgba))!.buffer
            .asUint8List()
            .take(4),
        [0, 0, 255, 255],
      );
      final exported = await renderer.frame(
        plan,
        plan.duration,
        scale: 1,
        hideHand: true,
      );
      expect(
        (await exported.toByteData(format: ImageByteFormat.rawRgba))!.buffer
            .asUint8List()
            .take(4),
        [255, 0, 0, 255],
      );
      preview.dispose();
      previewPicture.dispose();
      exported.dispose();
    },
  );
  test('small traces retain fine detail and empty ink gets a real boundary', () {
    const color =
        '<svg width="100" height="40"><path d="M1 1 L2 1 L2 2 Z" fill="#ffffff"/></svg>';
    final result = combineLocalTrace({'color': color, 'pen': '<svg/>'});
    expect(XmlDocument.parse(result).findAllElements('path').length, 2);
    expect(localTracePenSource(result), contains('M1 1'));
  });
  test('large dual-geometry trace remains renderable past codec paint limit', () async {
    final paths = List.generate(
      66000,
      (i) =>
          '<path d="M0 0H2V2H0Z" fill="#${i.toRadixString(16).padLeft(6, '0')}"/>',
    ).join();
    final source =
        '<svg xmlns="http://www.w3.org/2000/svg" width="2" height="2" data-mbsketch-trace="$penTraceVersion">$paths<defs><g id="mbsketch-pen-geometry"><path d="M0 0L2 2"/></g></defs></svg>';
    final picture = await SvgPaint(source, {}).load();
    final image = await picture.picture.toImage(2, 2);
    final rgba = (await image.toByteData(format: ImageByteFormat.rawRgba))!
        .buffer
        .asUint8List();
    expect(rgba.take(4), [1, 1, 207, 255]);
    image.dispose();
    picture.picture.dispose();
  });
}

class _FixedArtworkStore extends ArtworkStore {
  _FixedArtworkStore(this.artwork);
  final Artwork artwork;
  @override
  Future<Artwork> load(Graphic graphic) async => artwork;
}
