import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('vector clip hides stroke pixels without changing path length', () async {
    final store = ArtworkStore();
    try {
      const source =
          '<svg width="100" height="100"><defs><clipPath id="half"><rect width="40" height="100"/></clipPath></defs><path d="M0 50H100" stroke="black" clip-path="url(#half)"/></svg>';
      final graphic = Graphic(
        svg: source,
        width: 100,
        height: 100,
        duration: 1,
      );
      final art = await store.load(graphic);
      expect(art.metrics.single.length, 100);
      expect(art.strokeLengths.single, 100);
      expect(art.strokeClips.single!.contains(const ui.Offset(20, 50)), isTrue);
      expect(
        art.strokeClips.single!.contains(const ui.Offset(60, 50)),
        isFalse,
      );
      final plan = await ProjectPlan.build(
        DoodleProject(
          settings: const ProjectSettings(hand: 4, strokeWidth: 2),
          scenes: [
            Scene(graphics: [graphic]),
          ],
        ),
        store,
      );
      final image = await DoodleRenderer(store).frame(plan, .75, scale: 1);
      try {
        final bytes = (await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!;
        int red(int x) => bytes.getUint8((50 * image.width + x) * 4);
        expect(red(20), lessThan(100));
        expect(red(60), 255);
      } finally {
        image.dispose();
      }
    } finally {
      await store.dispose();
    }
  });
  test(
    'nested group clips intersect in transformed document coordinates',
    () async {
      final store = ArtworkStore();
      try {
        final art = await store.load(
          Graphic(
            svg: '<svg width="100" height="100"><defs><clipPath id="a"><rect width="60" height="80"/></clipPath><clipPath id="b"><rect x="30" width="60" height="80"/></clipPath></defs><g transform="translate(10 10)" clip-path="url(#a)"><g clip-path="url(#b)"><path d="M0 20H90" stroke="black"/></g></g></svg>',
          ),
        );
        final clip = art.strokeClips.single!;
        expect(clip.contains(const ui.Offset(50, 30)), isTrue);
        expect(clip.contains(const ui.Offset(20, 30)), isFalse);
        expect(clip.contains(const ui.Offset(80, 30)), isFalse);
      } finally {
        await store.dispose();
      }
    },
  );
  test(
    'unsupported referenced clip geometry remains explicitly warned',
    () async {
      final store = ArtworkStore();
      try {
        final art = await store.load(
          Graphic(
            svg: '<svg width="100" height="100"><defs><clipPath id="c" clipPathUnits="objectBoundingBox"><use href="#missing"/></clipPath></defs><path d="M0 0L100 100" clip-path="url(#c)"/></svg>',
          ),
        );
        expect(
          art.warnings.any((w) => w.contains('not yet supported')),
          isTrue,
        );
        expect(art.strokeClips.single, isNull);
      } finally {
        await store.dispose();
      }
    },
  );
  test(
    'object bounds exclude stroke and apply target transform once',
    () async {
      final store = ArtworkStore();
      try {
        final art = await store.load(
          Graphic(
            svg: '<svg width="200" height="200"><defs><clipPath id="c" clipPathUnits="objectBoundingBox"><rect width=".5" height="1"/></clipPath></defs><rect x="20" y="30" width="80" height="40" stroke="black" stroke-width="10" transform="translate(10 20)" clip-path="url(#c)"/></svg>',
          ),
        );
        final clip = art.strokeClips.single!;
        expect(clip.getBounds(), const ui.Rect.fromLTRB(30, 50, 70, 90));
        expect(clip.contains(const ui.Offset(50, 60)), isTrue);
        expect(clip.contains(const ui.Offset(80, 60)), isFalse);
      } finally {
        await store.dispose();
      }
    },
  );
  test('relative group clip uses union of transformed child bounds', () async {
    final store = ArtworkStore();
    try {
      final art = await store.load(
        Graphic(
          svg: '<svg width="200" height="200"><defs><clipPath id="c" clipPathUnits="objectBoundingBox"><rect width=".5" height="1"/></clipPath></defs><g transform="translate(10 20)" clip-path="url(#c)"><rect x="20" y="30" width="20" height="40"/><rect x="20" y="30" width="20" height="40" transform="translate(60 0)"/></g></svg>',
        ),
      );
      expect(art.strokeClips, hasLength(2));
      for (final clip in art.strokeClips) {
        expect(clip!.getBounds(), const ui.Rect.fromLTRB(30, 50, 70, 90));
      }
    } finally {
      await store.dispose();
    }
  });
  test('clip use composes target, use, position and shape transforms', () {
    final clips = <ui.Path?>[];
    SvgContours.parse(
      '<svg><defs><rect id="shape" width="10" height="20" transform="translate(2 3)" stroke="red" stroke-width="20" opacity="0"/><clipPath id="c"><use href="#shape" x="5" y="7" transform="scale(2)"/></clipPath></defs><path d="M0 0L100 100" transform="translate(10 20)" clip-path="url(#c)"/></svg>',
      onStrokeClips: clips.addAll,
    );
    expect(clips.single!.getBounds(), const ui.Rect.fromLTRB(24, 40, 44, 80));
  });
  test('clip use supports xlink and geometric clip-rule holes', () {
    final clips = <ui.Path?>[];
    SvgContours.parse(
      '<svg xmlns:xlink="http://www.w3.org/1999/xlink"><defs><path id="shape" d="M0 0H100V100H0Z M20 20H80V80H20Z" fill-rule="nonzero"/><clipPath id="c"><use xlink:href="#shape" clip-rule="evenodd"/></clipPath></defs><path d="M0 0L100 100" clip-path="url(#c)"/></svg>',
      onStrokeClips: clips.addAll,
    );
    expect(clips.single!.contains(const ui.Offset(10, 10)), isTrue);
    expect(clips.single!.contains(const ui.Offset(50, 50)), isFalse);
  });
  test('indirect, cyclic and external clip references remain warned', () {
    for (final href in ['#cycle', 'https://example.com/shape.svg#shape']) {
      final clips = <ui.Path?>[];
      final result = SvgContours.parse(
        '<svg><defs><use id="cycle" href="#cycle"/><clipPath id="c"><use href="$href"/></clipPath></defs><path d="M0 0L100 100" clip-path="url(#c)"/></svg>',
        onStrokeClips: clips.addAll,
      );
      expect(clips.single, isNull);
      expect(result.$2.any((w) => w.contains('not yet supported')), isTrue);
    }
  });
  test(
    'referenced clips hide animated pixels without shortening timing',
    () async {
      final store = ArtworkStore();
      try {
        final graphic = Graphic(
          svg: '<svg width="100" height="100"><defs><rect id="shape" width="40" height="100"/><clipPath id="c"><use href="#shape"/></clipPath></defs><path d="M0 50H100" stroke="black" clip-path="url(#c)"/></svg>',
          width: 100,
          height: 100,
          duration: 1,
        );
        final art = await store.load(graphic);
        expect(art.strokeLengths.single, 100);
        expect(art.metrics.single.length, 100);
        final plan = await ProjectPlan.build(
          DoodleProject(
            settings: const ProjectSettings(hand: 4, strokeWidth: 2),
            scenes: [
              Scene(graphics: [graphic]),
            ],
          ),
          store,
        );
        final image = await DoodleRenderer(store).frame(plan, .75, scale: 1);
        try {
          final bytes = (await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          ))!;
          expect(bytes.getUint8((50 * image.width + 20) * 4), lessThan(100));
          expect(bytes.getUint8((50 * image.width + 60) * 4), 255);
        } finally {
          image.dispose();
        }
      } finally {
        await store.dispose();
      }
    },
  );
  test(
    'nested viewport clips before viewBox scaling and retains full path',
    () {
      final clips = <ui.Path?>[];
      final result = SvgContours.parse(
        '<svg width="200" height="200"><svg x="20" y="30" width="80" height="40" viewBox="0 0 10 10"><path d="M-10 5H20"/></svg></svg>',
        onStrokeClips: clips.addAll,
      );
      expect(clips.single!.getBounds(), const ui.Rect.fromLTWH(20, 30, 80, 40));
      expect(result.$1.single.computeMetrics().single.length, 120);
      expect(clips.single!.contains(const ui.Offset(25, 50)), isTrue);
    },
  );
  test('visible overflow preserves ancestor clipping and is not inherited', () {
    final clips = <ui.Path?>[];
    SvgContours.parse(
      '<svg width="200" height="200"><svg width="100" height="100"><svg x="10" width="20" height="20" overflow="visible"><path d="M0 10H100"/><svg x="5" width="10" height="10"><path d="M0 5H100"/></svg></svg></svg></svg>',
      onStrokeClips: clips.addAll,
    );
    expect(clips[0]!.getBounds(), const ui.Rect.fromLTWH(0, 0, 100, 100));
    expect(clips[1]!.getBounds(), const ui.Rect.fromLTWH(15, 0, 10, 10));
  });
  test('symbol use clips its viewport and zero viewport renders nothing', () {
    final clips = <ui.Path?>[];
    final result = SvgContours.parse(
      '<svg width="200" height="200"><defs><symbol id="s" viewBox="0 0 10 10"><path d="M-10 5H20"/></symbol></defs><use href="#s" x="20" y="30" width="40" height="20"/><svg width="0" height="10"><path d="M0 0H100"/></svg></svg>',
      onStrokeClips: clips.addAll,
    );
    expect(result.$1, hasLength(1));
    expect(clips.single!.getBounds(), const ui.Rect.fromLTWH(20, 30, 40, 20));
  });
  test(
    'nested viewport clips animated pixels while preserving duration',
    () async {
      final store = ArtworkStore();
      try {
        final graphic = Graphic(
          svg: '<svg width="100" height="100"><svg x="20" y="20" width="40" height="60"><path d="M-20 30H80" stroke="black"/></svg></svg>',
          width: 100,
          height: 100,
          duration: 1,
        );
        final art = await store.load(graphic);
        expect(art.strokeLengths.single, 100);
        final plan = await ProjectPlan.build(
          DoodleProject(
            settings: const ProjectSettings(hand: 4, strokeWidth: 2),
            scenes: [
              Scene(graphics: [graphic]),
            ],
          ),
          store,
        );
        final image = await DoodleRenderer(store).frame(plan, .75, scale: 1);
        try {
          final bytes = (await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          ))!;
          int red(int x) => bytes.getUint8((50 * image.width + x) * 4);
          expect(red(10), 255);
          expect(red(30), lessThan(100));
          expect(red(70), 255);
        } finally {
          image.dispose();
        }
      } finally {
        await store.dispose();
      }
    },
  );
}
