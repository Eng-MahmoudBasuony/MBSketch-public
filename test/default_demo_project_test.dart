import 'dart:convert';
import 'dart:ui';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart' show Size, SizedBox;
import 'package:mbsketch/features/editor/presentation/editor_window/editor_app.dart';
import 'package:mbsketch/app/bootstrap/mbsketch_app.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/library/application/default_demo_project.dart';
import 'package:mbsketch/core/document/domain/drawing_hands.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/library/data/built_in_templates.dart';
import 'package:mbsketch/core/rendering/local_trace_svg.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/rendering/svg_paint.dart';
import 'package:xml/xml.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('painted-only contours honor inherited paint and transparent ancestors while retaining legacy geometry', () {
    const source =
        '<svg xmlns="http://www.w3.org/2000/svg" width="100" height="100">'
        '<rect width="100" height="100" fill="none"/>'
        '<g opacity="0"><rect x="80" y="80" width="10" height="10"/></g>'
        '<g fill="none"><rect x="70" y="70" width="10" height="10"/></g>'
        '<g fill-opacity="0"><rect x="60" y="60" width="10" height="10"/></g>'
        '<g fill="none" stroke="black" stroke-width="0"><path d="M50 50H55"/></g>'
        '<g fill="none" stroke="black" stroke-opacity="0"><path d="M40 40H45"/></g>'
        '<rect x="10" y="10" width="10" height="10"/>'
        '<g fill="none" stroke="black"><path d="M20 30H30"/></g>'
        '</svg>';
    final visible = SvgContours.parse(source, paintedOnly: true).$1;
    expect(visible, hasLength(2));
    expect(visible.first.getBounds(), const Rect.fromLTWH(10, 10, 10, 10));
    expect(visible.last.getBounds(), const Rect.fromLTRB(20, 30, 30, 30));
    expect(SvgContours.parse(source).$1.length, greaterThan(visible.length));
  });

  test(
    'official assets retain exact upstream bytes and independent demo layers',
    () async {
      final hashes = {
        dashDemoAsset:
            '81cc7c7ddcb6f333b5299244bdb9bea6967afd2241f1e7215af5a522073cf4dc',
        flutterDemoAsset:
            '147e0e0ed83205719f0614c5133595f4b68e198ca6e2931bf4b65383a15f37d5',
      };
      for (final entry in hashes.entries) {
        final data = await rootBundle.load(entry.key);
        expect(
          sha256
              .convert(
                data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
              )
              .toString(),
          entry.value,
        );
      }
      final project = await createDefaultDemoProject();
      final graphics = project.scenes.single.graphics;
      expect(DoodleProject.decode(project.encode()).toJson(), project.toJson());
      expect(graphics.map((g) => g.name), [
        'Your Title Here',
        'Dash',
        'Flutter logo',
      ]);
      expect(graphics.map((g) => g.id).toSet(), hasLength(3));
      expect(project.settings.entrance, Entrance.handDrawn);
      for (var i = 0; i < 2; i++) {
        final original = XmlDocument.parse(
          await rootBundle.loadString(hashes.keys.elementAt(i)),
        ).rootElement;
        final prepared = XmlDocument.parse(graphics[i + 1].svg!).rootElement;
        expect(
          prepared.children.map((n) => n.toXmlString()).toList(),
          original.children.map((n) => n.toXmlString()).toList(),
        );
        expect(
          prepared.getAttribute('viewBox'),
          original.getAttribute('viewBox'),
        );
        expect(
          prepared.getAttribute('data-mbsketch-reveal'),
          contourPaintReveal,
        );
      }
    },
  );

  test('catalog appends both assets and preparation leaves ordinary assets unchanged', () async {
    final catalog = jsonDecode(
      await rootBundle.loadString('assets/library/catalog.json'),
    ) as List;
    expect(
      catalog
          .where((v) => v['category'] == 'Graphics')
          .take(2)
          .map((v) => v['asset']),
      [dashDemoAsset, flutterDemoAsset],
    );
    for (final asset in [dashDemoAsset, flutterDemoAsset]) {
      final item = Map<String, dynamic>.from(
        catalog.singleWhere((v) => v['asset'] == asset),
      );
      expect(item['category'], 'Graphics');
      final original = await rootBundle.loadString(asset);
      expect(
        prepareBuiltInArtwork(original, item),
        contains('data-mbsketch-reveal="$contourPaintReveal"'),
      );
      expect(prepareBuiltInArtwork(original, const {}), same(original));
    }
    expect(
      catalog.any((v) => v['asset'] == 'assets/library/peep-43.svg'),
      true,
    );
  });

  test('original vector paint survives contour reveal with real ink and hand paths', () async {
    final project = await createDefaultDemoProject();
    final store = ArtworkStore();
    addTearDown(store.dispose);
    final plan = await ScenePlan.build(
      project.scenes.single,
      project.settings,
      store,
    );
    expect(plan.duration, closeTo(6, 1e-9));
    expect(plan.graphics.first.start, 0);
    for (var i = 1; i < plan.graphics.length; i++) {
      final previous = plan.graphics[i - 1], current = plan.graphics[i];
      expect(
        current.start - previous.start - previous.duration,
        closeTo(.3, 1e-9),
        reason: 'New demo delays are short pauses after the preceding drawing, not absolute start times',
      );
    }
    for (final graphic in project.scenes.single.graphics.skip(1)) {
      final art = await store.load(graphic);
      expect(art.contourReveal, isNotNull);
      expect(art.contourReveal!.hasInk, true);
      expect(art.metrics, isNotEmpty);
      expect(
        art.preview,
        isNull,
        reason: 'Original vectors must not use a small icon bitmap cache',
      );
      final source = XmlDocument.parse(graphic.svg!);
      source.rootElement.removeAttribute('data-mbsketch-reveal');
      final warnings = <String>{};
      final original = await SvgPaint(source.toXmlString(), warnings).load();
      try {
        Future<List<int>> pixels(void Function(Canvas) paint) async {
          final rec = PictureRecorder();
          final scale =
              480 /
              (art.size.width > art.size.height
                  ? art.size.width
                  : art.size.height);
          paint(Canvas(rec)..scale(scale));
          final pic = rec.endRecording();
          final image = await pic.toImage(
            (art.size.width * scale).ceil(),
            (art.size.height * scale).ceil(),
          );
          try {
            return (await image.toByteData(format: ImageByteFormat.rawRgba))!
                .buffer
                .asUint8List()
                .toList();
          } finally {
            image.dispose();
            pic.dispose();
          }
        }

        final finalPaint = await pixels((c) => art.paint(c));
        expect(
          finalPaint,
          await pixels((c) => c.drawPicture(original.picture)),
        );
        final partial = await pixels((c) {
          c.saveLayer(Offset.zero & art.size, Paint());
          art.paint(c);
          c.saveLayer(
            Offset.zero & art.size,
            Paint()..blendMode = BlendMode.dstIn,
          );
          art.contourReveal!.paintMask(c, .4);
          c.restore();
          c.restore();
        });
        var visible = 0, finished = 0;
        for (var n = 3; n < partial.length; n += 4) {
          if (partial[n] > 0) visible++;
          if (finalPaint[n] > 0) finished++;
        }
        expect(
          visible,
          greaterThan(0),
          reason: '${graphic.name} must already show its original source ink',
        );
        expect(visible, lessThan(finished));
        for (final point in art.contourReveal!.points) {
          expect(point.dx, inInclusiveRange(-.1, art.size.width + .1));
          expect(point.dy, inInclusiveRange(-.1, art.size.height + .1));
          final nearest = art.metrics
              .expand(
                (m) => List.generate(
                  200,
                  (i) => m.getTangentForOffset(m.length * i / 199)?.position,
                ),
              )
              .whereType<Offset>()
              .map((p) => (p - point).distance)
              .reduce((a, b) => a < b ? a : b);
          final scale =
              480 /
              (art.size.width > art.size.height
                  ? art.size.width
                  : art.size.height);
          final w = (art.size.width * scale).ceil(),
              h = (art.size.height * scale).ceil();
          final x = (point.dx * scale).round(), y = (point.dy * scale).round();
          var nearbyInk = false;
          for (var dy = -4; dy <= 4; dy++) {
            for (var dx = -4; dx <= 4; dx++) {
              final px = x + dx, py = y + dy;
              if (px >= 0 &&
                  px < w &&
                  py >= 0 &&
                  py < h &&
                  finalPaint[(py * w + px) * 4 + 3] > 0) {
                nearbyInk = true;
              }
            }
          }
          expect(
            nearbyInk,
            true,
            reason:
                '${graphic.name} hand at $point must follow painted geometry, not empty viewport space',
          );
          expect(
            nearest,
            lessThan(8),
            reason: 'Hand guide must lie on actual source contours',
          );
        }
      } finally {
        original.picture.dispose();
      }
    }
    final ordinary = await store.load(
      Graphic(svg: await rootBundle.loadString(dashDemoAsset)),
    );
    expect(ordinary.revealPaint, false);
    expect(ordinary.contourReveal, isNull);
  });
  testWidgets(
    'real default consumer loads separate official layers and inserts built-ins without replacing the document',
    (tester) async {
      final previous = SharedPreferencesAsyncPlatform.instance;
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      await tester.binding.setSurfaceSize(const Size(1360, 850));
      try {
        await tester.pumpWidget(const MBSketchApp(showDemo: true));
        final dynamic window = tester.state(find.byType(EditorWindow));
        for (
          var i = 0;
          i < 500 &&
              (window.startup.state.ready != true || window.editor.state.busy);
          i++
        ) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)),
          );
          await tester.pump(const Duration(milliseconds: 10));
        }
        expect(window.startup.state.ready, true);
        expect(window.editor.state.busy, false);
        final DoodleProject before = window.editor.state.project;
        expect(
          additionalHands[before.settings.hand - 6].asset,
          'wheat-black-fineliner-right-v1',
        );
        final blankSettings = DoodleProject().settings;
        expect(blankSettings.hand, 0);
        expect(before.settings.boardBackground, blankSettings.boardBackground);
        expect(before.scenes.single.graphics.map((g) => g.name), [
          'Your Title Here',
          'Dash',
          'Flutter logo',
        ]);
        final List<Map<String, dynamic>> catalog = window.catalog;
        for (final asset in [dashDemoAsset, flutterDemoAsset]) {
          await tester.runAsync(
            () async => await window.addAsset(
              catalog.singleWhere((v) => v['asset'] == asset),
            ),
          );
        }
        await tester.pump();
        final DoodleProject after = window.editor.state.project;
        expect(after.id, before.id);
        expect(after.scenes.single.graphics, hasLength(5));
        expect(
          after.scenes.single.graphics.take(3).map((g) => g.id),
          before.scenes.single.graphics.map((g) => g.id),
        );
        expect(
          after.scenes.single.graphics
              .skip(3)
              .every(
                (g) => g.svg!.contains(
                  'data-mbsketch-reveal="$contourPaintReveal"',
                ),
              ),
          true,
        );
        final savedLibrary = window.libraryCubit.state.graphics;
        final DoodleProject preTemplate = window.editor.state.project;
        expect(BuiltInTemplates.names.first, BuiltInTemplates.flutterDash);
        await tester.runAsync(
          () async => await window.addTemplate(BuiltInTemplates.flutterDash),
        );
        await tester.pump();
        final DoodleProject templated = window.editor.state.project;
        expect(templated.id, preTemplate.id);
        expect(templated.scenes, hasLength(preTemplate.scenes.length + 1));
        expect(
          templated.scenes.first.toJson(),
          preTemplate.scenes.first.toJson(),
        );
        expect(templated.scenes.last.graphics.map((g) => g.name), [
          'Your Title Here',
          'Dash',
          'Flutter logo',
        ]);
        expect(window.libraryCubit.state.graphics, same(savedLibrary));
        window.editor.undo();
        await tester.pump();
        expect(window.editor.state.project.toJson(), preTemplate.toJson());
        expect(window.editor.canUndo, true);
        window.editor.undo();
        await tester.pump();
        expect(
          window.editor.state.project.scenes.single.graphics,
          hasLength(4),
        );
        expect(tester.takeException(), isNull);
      } finally {
        await tester.pumpWidget(const SizedBox());
        SharedPreferencesAsyncPlatform.instance = previous;
        await tester.binding.setSurfaceSize(null);
      }
    },
  );
}
