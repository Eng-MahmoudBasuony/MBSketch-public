import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/color_work.dart';
import 'package:mbsketch/core/rendering/object_color.dart';
import 'package:mbsketch/core/rendering/object_guides.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/features/automation/domain/tracing/separate_artwork.dart';

import 'automation/contracts/trace_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const size = Size(400, 200);
  List<Offset> box(double width, double height) => [
    const Offset(10, 10),
    Offset(10 + width, 10),
    Offset(10 + width, 10 + height),
    Offset(10, 10 + height),
    const Offset(10, 10),
  ];
  final square = ColorContour(box(100, 100));
  final detailed = ColorContour(square.points, details: 5, detailLength: 260);
  final narrow = ColorContour(box(175, 25));

  test('equal perimeter shapes receive area and detail dependent time', () {
    double time(ColorContour c) => suggestedColorSeconds(size, [c]);
    expect(square.length, narrow.length);
    expect(time(square), greaterThan(time(narrow)));
    expect(time(detailed), greaterThan(time(square)));
    double weight(ColorContour c) => colorStrokes(size, 2, [
      c,
    ], adaptive: true).fold(0.0, (a, s) => a + s.weight);
    expect(weight(detailed), greaterThan(weight(square)));
    expect(weight(square), greaterThan(weight(narrow)));
  });

  test('short budgets simplify strokes while pressure loads and tapers', () {
    final short = colorStrokes(size, .1, [square], adaptive: true).toList();
    final long = colorStrokes(size, 3, [square], adaptive: true).toList();
    expect(short.length, lessThan(long.length));
    final stroke = short.single;
    final peak = stroke.sample(.5).pressure!;
    expect(stroke.sample(.05).pressure, lessThan(peak));
    expect(stroke.sample(.95).pressure, lessThan(peak));
    expect(stroke.sample(.5).tip, stroke.sample(.5).tip);
    final old = colorStrokes(size, .1, [square], adaptive: false).first;
    expect(old.sample(.5).pressure, isNull);
    expect(old.sample(.5).tip, isNot(stroke.sample(.5).tip));
  });

  test('ribbon width reflects pressure and leaves both ends tapered', () {
    final line = ColorContour([
      for (var i = 0; i <= 20; i++) Offset(10 + i * 10, 50),
    ]);
    final stroke = colorStrokes(size, 2, [line], adaptive: true).single;
    final mask = stroke.sample(1).mask;
    expect(mask.contains(const Offset(110, 53)), isTrue);
    expect(mask.contains(const Offset(11, 53)), isFalse);
    expect(mask.contains(const Offset(209, 53)), isFalse);
  });

  test('independent seeks never erase settled color inside an object', () {
    final route = ObjectColor.compile(size, 3, [detailed], adaptive: true)!;
    final seen = <Offset>{};
    for (var i = 0; i <= 120; i++) {
      final mark = route.at(i / 120);
      for (var x = 13.0; x < 110; x += 6) {
        for (var y = 13.0; y < 110; y += 6) {
          final p = Offset(x, y);
          if (mark.mask.contains(p)) {
            seen.add(p);
          } else if (seen.contains(p)) {
            fail('Lost color at $p in frame $i');
          }
        }
      }
    }
    expect(seen.length, 17 * 17);
    expect(route.at(.15).tip, route.at(.15).tip);
  });

  test(
    'separation persists adaptive timing and measures enclosed details',
    () async {
      final store = ArtworkStore();
      addTearDown(store.dispose);
      const settings = ProjectSettings();
      Future<ScenePlan> build(List<Graphic> layers) =>
          ScenePlan.build(Scene(graphics: layers), settings, store);
      final source = (await build([await traceFixture()])).graphics.single;
      Future<GraphicPlan> compile(bool detail) async {
        final result = await separateArtwork(
          source,
          store,
          settings,
          {'separate': 'visual', 'autoTiming': true},
          () => true,
          (_, _, _, _) async => [
            (
              name: 'sample',
              paths: [
                'M 10 10 L 80 10 L 80 40 L 10 40 Z',
                if (detail) 'M 22 21 L 65 21',
              ],
            ),
          ],
        );
        final doc = DoodleProject(scenes: [Scene(graphics: result.layers)]);
        final plan = await build(
          DoodleProject.decode(doc.encode()).scenes.single.graphics,
        );
        final finish = plan.graphics.last;
        final parts = colorContours(
          finish.graphic,
          finish.artwork.size,
          plan.graphics,
        );
        expect(parts.single.details, detail ? 1 : 0);
        expect(finish.graphic.sourceJson[adaptiveColorKey], isTrue);
        expect(finish.objectColor, isNotNull);
        return finish;
      }

      final simple = await compile(false);
      final complex = await compile(true);
      expect(complex.duration, greaterThan(simple.duration));
    },
  );
}
