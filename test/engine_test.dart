import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/graphic_transform.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';

const line =
    '<svg xmlns="http://www.w3.org/2000/svg" width="100" height="100"><path d="M10 50 L90 50" fill="none" stroke="red" stroke-width="2"/></svg>';
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ArtworkStore art;
  setUp(() => art = ArtworkStore());
  tearDown(() => art.dispose());
  for (final ease in CameraEase.values) {
    test('reference camera endpoints: ${ease.name}', () {
      expect(cameraEasing(-1, ease), 0);
      expect(cameraEasing(2, ease), 1);
    });
  }
  test('reference quadratic camera curves', () {
    expect(cameraEasing(.3, CameraEase.easeIn), closeTo(.09, 1e-12));
    expect(cameraEasing(.3, CameraEase.easeOut), closeTo(.51, 1e-12));
    expect(cameraEasing(.25, CameraEase.easeInOut), .125);
    expect(cameraEasing(.75, CameraEase.easeInOut), .875);
  });
  test('camera focus maps to viewport centre and holds during gaps', () {
    final scene = Scene(
      cameras: [
        CameraMove(
          start: 1,
          end: 2,
          fromX: 300,
          fromY: 200,
          toX: 300,
          toY: 200,
          fromZoom: 2.5,
          toZoom: 2.5,
        ),
      ],
    );
    expect(
      resolveCamera(scene, const ui.Size(960, 540), 0).translate,
      ui.Offset.zero,
    );
    final state = resolveCamera(scene, const ui.Size(960, 540), 4);
    expect(
      const ui.Offset(300, 200) * state.scale + state.translate,
      const ui.Offset(480, 270),
    );
  });
  test('last started camera takes precedence in overlaps', () {
    final scene = Scene(
      cameras: [
        CameraMove(start: 2, end: 4, fromZoom: 3, toZoom: 3),
        CameraMove(start: 0, end: 5, fromZoom: 1, toZoom: 1),
      ],
    );
    expect(resolveCamera(scene, const ui.Size(960, 540), 3).scale, 3);
  });
  test('original project JSON excludes add-scene placeholder and round trips groups', () {
    final p = DoodleProject.decode(
      jsonEncode({
        'Title': 'Reference',
        'Scenes': [
          {
            'Name': '1',
            'Graphics': [
              {
                '\$type': 'drawing',
                'Name': 'line',
                'SVGText': line,
                'GroupId': 'group',
              },
            ],
          },
          {'Name': '+'},
        ],
      }),
    );
    expect(p.scenes.length, 1);
    expect(
      DoodleProject.decode(p.encode()).scenes.first.graphics.first.groupId,
      'group',
    );
  });
  test('hidden graphics contribute neither duration nor delay', () async {
    final p = DoodleProject(
      scenes: [
        Scene(
          graphics: [
            Graphic(svg: line, delay: 2, duration: 3),
            Graphic(svg: line, delay: 99, duration: 99, visible: false),
            Graphic(svg: line, delay: 1, duration: 2),
          ],
        ),
      ],
    );
    final plan = await ProjectPlan.build(p, art);
    expect(plan.duration, 8);
    expect(plan.segments.first.plan.graphics.last.start, 6);
  });
  test(
    'camera duration extends scene and transition belongs to outgoing scene',
    () async {
      final p = DoodleProject(
        settings: const ProjectSettings(transition: Transition.crossfade),
        scenes: [
          Scene(
            graphics: [Graphic(svg: line, duration: 1)],
            cameras: [CameraMove(end: 3)],
            transitionOverride: 3,
          ),
          Scene(graphics: [Graphic(svg: line, duration: 2)]),
        ],
      );
      final plan = await ProjectPlan.build(p, art);
      expect(plan.duration, 5.6);
      expect(plan.segments[1].transition, Transition.wipe);
      expect(plan.segments[1].contentStart, 3.6);
    },
  );
  test(
    'empty and zero duration graphics have deterministic boundaries',
    () async {
      final p = DoodleProject(
        scenes: [
          Scene(graphics: [Graphic(svg: line, duration: 0, delay: 1)]),
        ],
      );
      final plan = await ProjectPlan.build(p, art);
      expect(plan.segments.first.plan.graphics.first.progress(.99), 0);
      expect(plan.segments.first.plan.graphics.first.progress(1), 1);
    },
  );
  test('path order, transforms and contours are preserved', () {
    final result = SvgContours.parse(
      '<svg width="200" height="100" viewBox="0 0 100 50"><g transform="translate(10 5)"><path d="M0 0L10 0 M20 0L30 0"/></g></svg>',
    );
    final metrics = result.$1.single.computeMetrics().toList();
    expect(metrics.length, 2);
    expect(metrics[0].length, 20);
    expect(
      metrics[0].getTangentForOffset(0)!.position,
      const ui.Offset(20, 10),
    );
    expect(
      metrics[1].getTangentForOffset(0)!.position,
      const ui.Offset(60, 10),
    );
  });
  test('SVG use preserves source order and breaks recursion', () {
    final paths = SvgContours.parse(
      '<svg><defs><path id="line" d="M0 0L10 0"/><g id="cycle"><use href="#cycle"/></g></defs><use href="#line" x="5"/><use href="#cycle"/></svg>',
    ).$1;
    expect(paths.length, 1);
    expect(paths.single.getBounds().left, 5);
  });
  test('all original library assets compile as vectors', () async {
    final catalog = jsonDecode(
      await rootBundle.loadString('assets/library/catalog.json'),
    ) as List;
    const legacyAssets = {
      'assets/library/shape-Rectangle.svg',
      'assets/library/shape-Rectangle-rounded.svg',
      'assets/library/shape-Square.svg',
      'assets/library/shape-Square-rounded.svg',
      'assets/library/shape-Circle.svg',
      'assets/library/shape-Ellipse-Vertical.svg',
      'assets/library/shape-Line-Horizontal.svg',
      'assets/library/shape-Triangle.svg',
      'assets/library/shape-Speech-Bubble.svg',
      'assets/library/shape-Thought-Bubble.svg',
      'assets/library/peep-102.svg',
      'assets/library/peep-43.svg',
      'assets/library/peep-61.svg',
      'assets/library/peep-64.svg',
      'assets/library/undraw_love_is_in_the_air_4uud.svg',
    };
    const officialAssets = {
      'assets/library/flutter-dash.svg',
      'assets/library/flutter-logomark.svg',
    };
    final expectedAssets = {...legacyAssets, ...officialAssets};
    final assetPaths = catalog.map((item) => item['asset']).toList();
    expect(assetPaths, unorderedEquals(expectedAssets));
    expect(
      assetPaths.toSet(),
      hasLength(assetPaths.length),
      reason: 'Every legacy and official asset must appear exactly once',
    );
    for (final item in catalog) {
      final svg = await rootBundle.loadString(item['asset']);
      final a = await art.load(Graphic(svg: svg));
      expect(a.metrics, isNotEmpty, reason: item['name']);
      expect(a.size.width, greaterThan(0));
    }
  });
  test(
    'text produces real glyph contours rather than reveal rectangles',
    () async {
      final a = await art.load(Graphic(text: 'MBSketch', fontSize: 40));
      expect(a.metrics.length, greaterThan(10));
      expect(a.length, greaterThan(100));
      expect(a.warnings, isEmpty);
    },
  );
  test(
    'rendering is deterministic after backwards seek and at completion',
    () async {
      final p = DoodleProject(
        settings: const ProjectSettings(hand: 4),
        scenes: [
          Scene(graphics: [Graphic(svg: line, x: 0, y: 0, duration: 1)]),
        ],
      );
      final plan = await ProjectPlan.build(p, art);
      final renderer = DoodleRenderer(art);
      Future<List<int>> pixels(double t) async {
        final frame = await renderer.frame(plan, t, scale: .25);
        try {
          return (await frame.toByteData())!.buffer.asUint8List().toList();
        } finally {
          frame.dispose();
        }
      }

      final before = await pixels(.25);
      await pixels(.9);
      expect(await pixels(.25), before);
      expect(await pixels(1), isNot(equals(before)));
    },
  );
  test(
    'selection move is one undo transaction; locked graphics remain fixed',
    () async {
      final a = Graphic(svg: line, x: 100),
          locked = Graphic(svg: line, x: 100, locked: true);
      final c = EditorCubit(
        art,
        project: DoodleProject(
          scenes: [
            Scene(graphics: [a, locked]),
          ],
        ),
      );
      await c.rebuild();
      c.selectAll();
      c.beginGesture();
      c.moveSelection(const ui.Offset(2, 0), history: false);
      c.moveSelection(const ui.Offset(3, 0), history: false);
      c.endGesture();
      expect(c.state.scene.graphics[0].x, 105);
      expect(c.state.scene.graphics[1].x, 100);
      c.undo();
      expect(c.state.scene.graphics[0].x, 100);
      await c.rebuild();
      await c.close();
    },
  );
  test(
    'rotated resize keeps the opposite visual corner fixed and undoes once',
    () async {
      final graphic = Graphic(
        svg: line,
        x: 100,
        y: 100,
        width: 80,
        height: 40,
        rotation: math.pi / 2,
      );
      final c = EditorCubit(
        art,
        project: DoodleProject(
          scenes: [
            Scene(graphics: [graphic]),
          ],
        ),
      );
      await c.rebuild();
      c.select(graphic.id);
      final fixed = rotatePoint(
        graphic.rect.topLeft,
        graphic.rect.center,
        graphic.rotation,
      );
      c.beginGesture();
      c.resizeSelection(const ui.Offset(20, 10));
      c.endGesture();
      final resized = c.state.scene.graphics.single;
      expect(
        rotatePoint(
          resized.rect.topLeft,
          resized.rect.center,
          resized.rotation,
        ),
        fixed,
      );
      c.undo();
      expect(c.state.scene.graphics.single.rect, graphic.rect);
      await c.rebuild();
      await c.close();
    },
  );
  test(
    'grouped paste remaps group identity and preserves independent originals',
    () async {
      final c = EditorCubit(
        art,
        project: DoodleProject(
          scenes: [
            Scene(
              graphics: [
                Graphic(svg: line, groupId: 'g'),
                Graphic(svg: line, groupId: 'g'),
              ],
            ),
          ],
        ),
      );
      await c.rebuild();
      c.selectAll();
      c.copy();
      c.paste();
      expect(c.state.scene.graphics.length, 4);
      expect(
        c.state.scene.graphics[2].groupId,
        c.state.scene.graphics[3].groupId,
      );
      expect(c.state.scene.graphics[2].groupId, isNot('g'));
      await c.rebuild();
      await c.close();
    },
  );
  test('reference asset frame evidence', () async {
    final p = DoodleProject(
      settings: const ProjectSettings(hand: 4),
      scenes: [
        Scene(
          graphics: [
            Graphic(
              svg: await rootBundle.loadString('assets/library/peep-43.svg'),
              x: 320,
              y: 100,
              width: 250,
              height: 350,
              duration: 2,
            ),
          ],
        ),
      ],
    );
    final plan = await ProjectPlan.build(p, art);
    final dir = Directory('artifacts')..createSync(recursive: true);
    for (final t in [.5, 1.0, 2.0]) {
      final image = await DoodleRenderer(art).frame(plan, t);
      final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!
          .buffer
          .asUint8List();
      File('${dir.path}/reference-port-$t.png').writeAsBytesSync(bytes);
      image.dispose();
    }
  });
}
