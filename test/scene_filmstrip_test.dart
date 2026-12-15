import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/appearance/presentation/appearance/appearance_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/features/timeline_view/presentation/timeline/widgets/scene_filmstrip.dart';
import 'package:mbsketch/features/design_system/presentation/theme/mbsketch_themes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('editor chrome is scoped; startup/reference and classic palettes retain their colors', () {
    final home = MBSketchThemes.build(
      Brightness.dark,
      'ar',
      AppearancePalette.reference,
    );
    final workspace = MBSketchThemes.build(
      Brightness.dark,
      'ar',
      AppearancePalette.reference,
      workspace: true,
    );
    expect(home.scaffoldBackgroundColor, ReferenceThemeTokens.base);
    expect(workspace.scaffoldBackgroundColor, EditorThemeTokens.background);
    final classic = MBSketchThemes.build(
      Brightness.dark,
      'en',
      AppearancePalette.classic,
    );
    expect(
      MBSketchThemes.build(
        Brightness.dark,
        'en',
        AppearancePalette.classic,
        workspace: true,
      ).scaffoldBackgroundColor,
      classic.scaffoldBackgroundColor,
    );
    expect(home.colorScheme.primary, workspace.colorScheme.primary);
  });
  test('cached intermediate filmstrip uses the shared renderer and releases its bounded raster images', () async {
    final store = ArtworkStore();
    final cache = FilmstripCache();
    final settings = const ProjectSettings();
    final scene = Scene(
      graphics: [
        Graphic(
          svg: '<svg width="100" height="50"><path d="M0 0L100 50" fill="none" stroke="black" stroke-width="3"/></svg>',
          width: 100,
          height: 50,
          duration: 4,
        ),
      ],
    );
    final plan = await ScenePlan.build(scene, settings, store);
    final renderer = DoodleRenderer(store);
    Future<List<int>> pixels(double time, bool cached) async {
      final cachedImage = await cache.thumbnail(plan, settings, time, renderer);
      if (cached) {
        final data = await cachedImage!.toByteData();
        return data!.buffer.asUint8List().toList();
      }
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.scale(
        cachedImage!.width / settings.size.width,
        cachedImage.height / settings.size.height,
      );
      canvas.clipRect(Offset.zero & settings.size);
      renderer.paintScene(canvas, settings, plan, time, showHand: false);
      final picture = recorder.endRecording();
      final image = await picture.toImage(
        cachedImage.width,
        cachedImage.height,
      );
      final data = await image.toByteData();
      final result = data!.buffer.asUint8List().toList();
      image.dispose();
      picture.dispose();
      return result;
    }

    try {
      for (final time in [0.0, 1.0, 2.0, 4.0]) {
        expect(await pixels(time, true), await pixels(time, false));
      }
      expect(await pixels(1, true), isNot(await pixels(4, true)));
      for (var i = 0; i < 120; i++) {
        await cache.thumbnail(plan, settings, i / 30, renderer);
      }
      expect(cache.count, lessThanOrEqualTo(FilmstripLimits.maxPictures));
      expect(cache.bytes, lessThanOrEqualTo(FilmstripLimits.maxBytes));
      cache.clear();
      expect(cache.count, 0);
      expect(cache.bytes, 0);
      final pending = cache.thumbnail(plan, settings, 3.25, renderer);
      cache.clear();
      expect(await pending, isNull);
      expect(cache.count, 0);
      final sameJob = cache.thumbnail(plan, settings, 3.5, renderer);
      expect(
        identical(sameJob, cache.thumbnail(plan, settings, 3.5, renderer)),
        isTrue,
      );
      await sameJob;
    } finally {
      cache.dispose();
      await store.dispose();
    }
  });
  test('retiring old plans cancels queued thumbnails and preserves unchanged scene images', () async {
    final store = ArtworkStore();
    final cache = FilmstripCache();
    final renderer = DoodleRenderer(store);
    final source = DoodleProject(
      scenes: [
        Scene(
          id: 'changed',
          graphics: [
            Graphic(
              svg: '<svg width="20" height="20"><rect width="20" height="20" fill="blue"/></svg>',
            ),
          ],
        ),
        Scene(
          id: 'unchanged',
          graphics: [
            Graphic(
              svg: '<svg width="20" height="20"><rect width="20" height="20" fill="red"/></svg>',
            ),
          ],
        ),
      ],
    );
    try {
      final before = await ProjectPlan.build(source, store);
      final settings = source.settings;
      final unchanged = before.segments.last.plan;
      final kept = await cache.thumbnail(unchanged, settings, .5, renderer);
      final old = before.segments.first.plan;
      final pending = [
        for (var i = 0; i < FilmstripLimits.maxPictures; i++)
          cache.thumbnail(old, settings, i / 100, renderer),
      ];
      final first = source.scenes.first;
      final next = source.copyWith(
        scenes: [
          first.copyWith(graphics: [first.graphics.first.copyWith(delay: .5)]),
          source.scenes.last,
        ],
      );
      final after = await ProjectPlan.build(next, store, previous: before);
      cache.retain(after);
      expect(cache.image(unchanged, settings, .5), same(kept));
      final fresh = cache.thumbnail(
        after.segments.first.plan,
        settings,
        .5,
        renderer,
      );
      expect(await fresh, isNotNull);
      expect(await Future.wait(pending), everyElement(isNull));
      expect(cache.count, 2);
      cache.retain(null);
      expect(cache.count, 0);
      expect(cache.bytes, 0);
    } finally {
      cache.dispose();
      await store.dispose();
    }
  });
}
