import 'dart:ui' as ui;

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/project_settings/presentation/project_settings/widgets/brand_controls.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/media/export_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'legacy watermark fields survive save without changing old projects',
    () {
      expect(ProjectSettings.fromJson({}).showBrand, isFalse);
      expect(DoodleProject().settings.showBrand, isFalse);
      final settings = const ProjectSettings().copyWith(
        showBrand: true,
        brandCorner: 'topLeft',
      );
      final restored = DoodleProject.decode(
        DoodleProject(settings: settings).encode(),
      ).settings;
      expect(restored.showBrand, isTrue);
      expect(restored.brandCorner, 'topLeft');
      expect(restored.copyWith(showBrand: false).brandCorner, 'topLeft');
      expect(
        ProjectSettings.fromJson({'MBSketchBrandCorner': 'invalid'})
            .brandCorner,
        'bottomRight',
      );
    },
  );
  test(
    'legacy watermark cannot add pixels to transparent preview or PNG export',
    () async {
      final store = ArtworkStore();
      addTearDown(store.dispose);
      final settings = const ProjectSettings(
        boardBackground: BoardBackground.transparent,
        showBrand: true,
        hand: 4,
      );
      final project = DoodleProject(
        settings: settings,
        scenes: [
          Scene(
            cameras: [CameraMove()],
            graphics: [
              Graphic(svg: '<svg width="1" height="1"/>', duration: 1),
            ],
          ),
        ],
      );
      final plan = await ProjectPlan.build(project, store);
      final renderer = DoodleRenderer(store);
      final first = await renderer.frame(plan, 0);
      final later = await renderer.frame(plan, .5);
      final data = (await first.toByteData())!.buffer.asUint8List();
      expect((await later.toByteData())!.buffer.asUint8List(), data);
      var visible = 0;
      for (var i = 3; i < data.length; i += 4) {
        expect(data[i], lessThanOrEqualTo(166));
        if (data[i] > 0) visible++;
      }
      expect(visible, 0);
      expect(data[3], 0);
      final off = await ProjectPlan.build(
        project.copyWith(settings: settings.copyWith(showBrand: false)),
        store,
      );
      final hidden = await renderer.frame(off, 0);
      expect(
        (await hidden.toByteData())!.buffer.asUint8List().every((v) => v == 0),
        isTrue,
      );
      final zip = ZipDecoder().decodeBytes(
        await ExportService().pngSequence(plan, renderer, (_) {}),
      );
      final codec = await ui.instantiateImageCodec(zip.files.last.content);
      final exported = (await codec.getNextFrame()).image;
      expect((await exported.toByteData())!.buffer.asUint8List(), data);
      first.dispose();
      later.dispose();
      hidden.dispose();
      exported.dispose();
      codec.dispose();
    },
  );
  test(
    'legacy watermark settings do not alter artwork colors or placement',
    () async {
      final store = ArtworkStore();
      addTearDown(store.dispose);
      final renderer = DoodleRenderer(store);
      for (final corner in [
        'topLeft',
        'topRight',
        'bottomLeft',
        'bottomRight',
      ]) {
        final settings = ProjectSettings(
          showBrand: true,
          brandCorner: corner,
          hand: 4,
        );
        final project = DoodleProject(
          settings: settings,
          scenes: [
            Scene(
              graphics: [
                Graphic(
                  svg: '<svg width="960" height="540"><rect width="960" height="540" fill="#2878cc"/></svg>',
                  width: 960,
                  height: 540,
                  duration: 0,
                ),
              ],
            ),
          ],
        );
        final plan = await ProjectPlan.build(project, store);
        final frame = await renderer.frame(plan, 0, scale: 1, hideHand: true);
        final bytes = (await frame.toByteData())!.buffer.asUint8List();
        for (var i = 0; i < bytes.length; i += 4) {
          expect(bytes.sublist(i, i + 4), [40, 120, 204, 255]);
        }
        frame.dispose();
      }
    },
  );
  testWidgets('snapshot-only logo switch and corner choice keep working', (
    tester,
  ) async {
    var settings = DoodleProject().settings;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => SingleChildScrollView(
              child: BrandControls(
                settings: settings,
                onChanged: (value) => setState(() => settings = value),
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.text('Show my logo in snapshots'), findsOneWidget);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(settings.showBrand, isTrue);
    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Top left').last);
    await tester.pumpAndSettle();
    expect(settings.brandCorner, 'topLeft');
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(settings.showBrand, isFalse);
    expect(tester.takeException(), isNull);
  });
}
