import 'dart:io';
import 'dart:ui' as ui;

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/domain/project.dart';
import 'package:mbsketch/engine/artwork.dart';
import 'package:mbsketch/engine/brand_signature.dart';
import 'package:mbsketch/engine/renderer.dart';
import 'package:mbsketch/engine/timeline.dart';
import 'package:mbsketch/infrastructure/export_service.dart';
import 'package:mbsketch/presentation/brand_controls.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('branding is opt-in, survives save and preserves old projects', () {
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
      ProjectSettings.fromJson({'MBSketchBrandCorner': 'invalid'}).brandCorner,
      'bottomRight',
    );
  });
  test(
    'logo keeps proportions and safe margins in every corner and aspect',
    () {
      for (final size in [
        const Size(960, 540),
        const Size(540, 960),
        const Size(540, 540),
      ]) {
        for (final corner in [
          'bottomRight',
          'bottomLeft',
          'topRight',
          'topLeft',
        ]) {
          final rect = BrandSignature.bounds(size, corner);
          expect((Offset.zero & size).contains(rect.topLeft), isTrue);
          expect((Offset.zero & size).contains(rect.bottomRight), isTrue);
          expect(rect.width / rect.height, closeTo(455 / 325, .0001));
        }
      }
    },
  );
  test('toggle controls transparent pixels; camera cannot move logo; PNG matches preview', () async {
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
          graphics: [Graphic(svg: '<svg width="1" height="1"/>', duration: 1)],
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
    expect(visible, greaterThan(100));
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
  });
  test(
    'logo never covers artwork and study preview uses original vector colors',
    () async {
      final store = ArtworkStore();
      addTearDown(store.dispose);
      final settings = DoodleProject().settings.copyWith(
        showBrand: true,
        hand: 4,
      );
      final renderer = DoodleRenderer(store);
      final covered = await ProjectPlan.build(
        DoodleProject(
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
        ),
        store,
      );
      final image = await renderer.frame(covered, 0, scale: 1);
      final data = (await image.toByteData())!.buffer.asUint8List();
      final rect = BrandSignature.bounds(settings.size, settings.brandCorner);
      for (var y = rect.top.ceil(); y < rect.bottom.floor(); y++) {
        for (var x = rect.left.ceil(); x < rect.right.floor(); x++) {
          final i = (y * image.width + x) * 4;
          expect(data.sublist(i, i + 4), [40, 120, 204, 255]);
        }
      }
      image.dispose();
      if (Platform.environment['BRAND_EVIDENCE'] != null) {
        final study = await ProjectPlan.build(
          DoodleProject(
            settings: settings,
            scenes: [
              Scene(
                graphics: [
                  Graphic(
                    text: 'نفهمها خطوة بخطوة',
                    x: 245,
                    y: 75,
                    width: 470,
                    height: 55,
                    duration: 0,
                  ),
                  Graphic(
                    svg: File(
                      'test/fixtures/svg_filters/hook_02_enter_action.svg',
                    ).readAsStringSync(),
                    x: 155,
                    y: 185,
                    width: 220,
                    height: 245,
                    duration: 0,
                  ),
                  Graphic(
                    svg: File(
                      'test/fixtures/svg_filters/hook_03_behind_command.svg',
                    ).readAsStringSync(),
                    x: 460,
                    y: 185,
                    width: 340,
                    height: 245,
                    duration: 0,
                  ),
                ],
              ),
            ],
          ),
          store,
        );
        final preview = await renderer.frame(study, 0, scale: 2);
        File('/tmp/mbsketch-brand-preview.png').writeAsBytesSync(
          (await preview.toByteData(format: ui.ImageByteFormat.png))!.buffer
              .asUint8List(),
        );
        preview.dispose();
      }
    },
  );
  testWidgets('show/hide switch and corner choice update settings', (
    tester,
  ) async {
    await tester.runAsync(BrandSignature.ensureLoaded);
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
