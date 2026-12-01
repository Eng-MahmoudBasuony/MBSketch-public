import 'dart:ui' as ui;

import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math_64.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/svg_stroke_lengths.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('polygon and equivalent closed path share timing and full geometry', () async {
    final store = ArtworkStore();
    try {
      final shapes = [
        '<polygon points="0,0 10,0 10,10"/>',
        '<path d="M0 0L10 0L10 10Z"/>',
      ];
      final arts = <Artwork>[];
      for (final shape in shapes) {
        arts.add(
          await store.load(
            Graphic(
              svg:
                  '<svg width="100" height="100"><g transform="scale(2,3)">$shape</g></svg>',
            ),
          ),
        );
      }
      expect(
        arts.first.strokeLengths.single,
        closeTo(50 + math.sqrt(1300), .001),
      );
      expect(arts.first.strokeLengths, arts.last.strokeLengths);
      expect(
        arts.first.metrics.single.length,
        closeTo(arts.last.metrics.single.length, .001),
      );
      expect(arts.first.metrics.single.isClosed, isTrue);
      final explicit = await store.load(
        Graphic(
          svg: '<svg width="100" height="100"><polygon points="0,0 10,0 10,10 0,0"/></svg>',
        ),
      );
      expect(explicit.strokeLengths.single, closeTo(20 + math.sqrt(200), .001));
    } finally {
      await store.dispose();
    }
  });

  test('implicit closing edge is excluded but explicit return is counted', () {
    expect(svgStrokeLengths('M0 0L10 0L10 10Z', Matrix4.identity()), [20]);
    final explicit = svgStrokeLengths(
      'M0 0L10 0L10 10L0 0Z',
      Matrix4.identity(),
    );
    expect(explicit.single, closeTo(20 + math.sqrt(200), .001));
    expect(
      svgStrokeLengths(
        'M0 0L10 0L10 10Z',
        Matrix4.identity(),
        includeClosingEdge: true,
      ).single,
      closeTo(explicit.single, .001),
    );
    expect(
      svgStrokeLengths(
        'M0 0L10 0',
        Matrix4.identity(),
        includeClosingEdge: true,
      ),
      [10],
    );
  });
  test('affine transform and multiple contours preserve source order', () {
    final matrix = Matrix4.identity()..scaleByDouble(2, 3, 1, 1);
    expect(svgStrokeLengths('M0 0L10 0L10 10Z M20 0L40 0', matrix), [50, 40]);
    expect(svgStrokeLengths('M0 0 M10 10 L20 10', matrix), [20]);
  });
  test('closed artwork times the WPF materialized edge and preserves open contours', () async {
    final store = ArtworkStore();
    try {
      final art = await store.load(
        Graphic(
          svg: '<svg width="40" height="10"><path d="M0 0L10 0L10 10Z M20 0L40 0"/></svg>',
        ),
      );
      expect(art.strokeLengths.first, closeTo(20 + math.sqrt(200), .001));
      expect(art.strokeLengths.last, 20);
      expect(art.strokeLength, closeTo(40 + math.sqrt(200), .001));
      expect(art.metrics.first.length, closeTo(20 + math.sqrt(200), .001));
      expect(art.length, closeTo(art.strokeLength, .001));
      expect(() => art.strokeLengths.add(1), throwsUnsupportedError);
    } finally {
      await store.dispose();
    }
  });
  test(
    'closed reveal reaches the corner at WPF timing without changing duration',
    () async {
      final store = ArtworkStore();
      try {
        final plan = await ProjectPlan.build(
          DoodleProject(
            settings: const ProjectSettings(hand: 4, strokeWidth: 1),
            scenes: [
              Scene(
                graphics: [
                  Graphic(
                    svg: '<svg width="40" height="10"><path d="M0 0L10 0L10 10Z M20 0L40 0"/></svg>',
                    x: 50,
                    y: 50,
                    width: 40,
                    height: 10,
                    duration: 1,
                  ),
                ],
              ),
            ],
          ),
          store,
        );
        final renderer = DoodleRenderer(store);
        // At width 1, WPF reveals by total flattened perimeter, including Z.
        final before = await renderer.frame(plan, .15, scale: 1);
        final after = await renderer.frame(plan, .30, scale: 1);
        try {
          final a = (await before.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          ))!;
          final b = (await after.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          ))!;
          final offset = (53 * before.width + 60) * 4;
          expect(a.getUint8(offset), 255);
          expect(b.getUint8(offset), lessThan(220));
        } finally {
          before.dispose();
          after.dispose();
        }
      } finally {
        await store.dispose();
      }
    },
  );
}
