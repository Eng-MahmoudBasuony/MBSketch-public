// QA-only real selected-layer geometry captures; no native device control.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'selected_geometry_workflow_test.dart' show SelectedGeometryFixture;

const geometryLabels = ['Width', 'Height', 'Rotation (°)', 'X', 'Y'];

void main() {
  setUpAll(SelectedGeometryFixture.fonts);
  final output = Platform.environment['MBSKETCH_GEOMETRY_CAPTURE'];
  final captures = <Map<String, Object?>>[];
  final crossings = <Map<String, Object?>>[];
  setUpAll(() async {
    if (output != null) {
      if (await Directory(output).exists()) {
        throw StateError('Fresh geometry capture group required');
      }
      await Directory(output).create(recursive: true);
    }
  });
  tearDownAll(() async {
    if (output == null) return;
    final fonts = <String, String>{};
    for (final path in [
      'assets/fonts/Inter-Regular.ttf',
      'assets/fonts/Tajawal-Regular.ttf',
      'fonts/MaterialIcons-Regular.otf',
    ]) {
      final bytes = await rootBundle.load(path);
      fonts[path] = sha256.convert(bytes.buffer.asUint8List()).toString();
    }
    final source = <String, String>{};
    for (final path in [
      'lib/features/editor/presentation/editor_window/editor_app.dart',
      'lib/features/design_system/presentation/fields/numeric_field.dart',
      'test/selected_geometry_workflow_test.dart',
      'test/selected_geometry_capture_test.dart',
    ]) {
      source[path] = sha256.convert(await File(path).readAsBytes()).toString();
    }
    await File('$output/capture-manifest.json').writeAsString(
      const JsonEncoder.withIndent('  ').convert({
        'protocol': 'Actual EditorWindow selected layers list crop and geometry field constraints; headless Flutter test only',
        'dpr': 1,
        'fonts': fonts,
        'rasterPngSha256': sha256
            .convert(base64Decode(SelectedGeometryFixture.rasterPng))
            .toString(),
        'matrix': {
          'locales': ['en', 'ar'],
          'themes': ['light', 'dark'],
          'widths': [560, 1360],
          'height': 900,
          'svgTextScales': [1, 1.2],
          'otherKindsTextScale': 1.2,
          'kinds': ['svg', 'text', 'image', 'multiple'],
        },
        'sourceHashes': source,
        'captures': captures,
        'crossings': crossings,
      }),
    );
  });

  Finder activeList(SelectedGeometryFixture f) {
    final list = find.byKey(const ValueKey('layer-inspector-scroll'));
    if (f.window.scaffoldKey.currentState!.isEndDrawerOpen == true) {
      return find.descendant(of: find.byType(Drawer), matching: list);
    }
    return list;
  }

  Finder activeField(SelectedGeometryFixture f, String label) =>
      find.descendant(of: activeList(f), matching: f.field(label));

  List<Object?> resources(SelectedGeometryFixture f) => [
    f.window.editor,
    f.window.store,
    f.window.art,
    f.window.audio,
    f.window.drawing,
    f.window.playbackScope,
    f.window.transform,
    f.window.previewTime,
    f.window.ticker,
  ];
  void sameResources(SelectedGeometryFixture f, List<Object?> original) {
    final current = resources(f);
    for (var i = 0; i < original.length; i++) {
      expect(identical(original[i], current[i]), isTrue);
    }
  }

  Map<String, Object?> fields(SelectedGeometryFixture f) => {
    for (final label in geometryLabels)
      label: () {
        final finder = activeField(f, label);
        expect(finder, findsOneWidget);
        final field = f.tester.widget<TextField>(finder);
        final rect = f.tester.getRect(finder);
        final render = f.tester.renderObject<RenderBox>(finder);
        Rect? rowRect;
        f.tester.element(finder).visitAncestorElements((element) {
          if (element.widget is Row) {
            final row = element.findRenderObject()! as RenderBox;
            rowRect = row.localToGlobal(Offset.zero) & row.size;
            return false;
          }
          return true;
        });
        return {
          'rowRect': rowRect == null
              ? null
              : [rowRect!.left, rowRect!.top, rowRect!.width, rowRect!.height],
          'rect': [rect.left, rect.top, rect.width, rect.height],
          'constraints': render.constraints.toString(),
          'text': field.controller!.text,
          'selectionBase': field.controller!.selection.baseOffset,
          'selectionExtent': field.controller!.selection.extentOffset,
          'focus': field.focusNode!.hasFocus,
          'direction': field.textDirection.toString(),
        };
      }(),
  };

  for (final locale in ['en', 'ar']) {
    for (final theme in [ThemeMode.light, ThemeMode.dark]) {
      for (final width in [560.0, 1360.0]) {
        for (final kind in ['svg', 'text', 'image', 'multiple']) {
          for (final scale in kind == 'svg' ? [1.0, 1.2] : [1.2]) {
            testWidgets(
              'selected geometry capture $locale ${theme.name} $width $kind $scale',
              (tester) async {
                final f = await SelectedGeometryFixture.open(
                  tester,
                  locale: locale,
                  theme: theme,
                  width: width,
                  textScale: scale,
                  kind: kind == 'multiple'
                      ? 'svg'
                      : kind == 'image'
                      ? 'raster'
                      : kind,
                );
                if (kind == 'multiple') {
                  f.editor.select('unrelated', additive: true);
                  await f.settle();
                  await f.inspect('selected');
                }
                await f.settle();
                f.editor.updateGraphic(
                  f.value().copyWith(
                    name:
                        'Geometry $kind with an extraordinarily long label اسم طويل جدًا لاختبار التخطيط',
                  ),
                );
                await f.settle();
                // Ordinary real Scrollable.ensureVisible exposes the geometry
                // fields without adding capture wrappers or requesting focus.
                if (width >= 1100) {
                  await tester.drag(
                    find.byKey(const ValueKey('timeline-divider')),
                    const Offset(0, 180),
                  );
                  await f.settle();
                  await tester.drag(
                    find.byKey(const ValueKey('layer-inspector-divider')),
                    const Offset(0, -180),
                  );
                  await f.settle();
                }
                await tester.ensureVisible(activeField(f, 'Width'));
                await f.settle();
                final original = resources(f);
                final project = f.editor.state.project;
                await f.settle();
                final list = activeList(f);
                expect(list, findsOneWidget);
                expect(
                  tester.takeException(),
                  isNull,
                  reason: 'actual layer field overflow/framework',
                );
                sameResources(f, original);
                expect(identical(project, f.editor.state.project), isTrue);
                final rect = tester.getRect(list);
                for (final label in geometryLabels) {
                  final fieldRect = tester.getRect(activeField(f, label));
                  expect(
                    rect.contains(fieldRect.topLeft),
                    isTrue,
                    reason: '$label top is visibly inside actual list',
                  );
                  expect(
                    fieldRect.right <= rect.right &&
                        fieldRect.bottom <= rect.bottom,
                    isTrue,
                    reason: '$label bottom is visibly inside actual list',
                  );
                }
                final observations = <String, Object?>{
                  'kind': kind,
                  'selection': f.editor.state.selection.toList()..sort(),
                  'fields': fields(f),
                  'resourcesSame': true,
                  'projectSame': true,
                };
                if (output == null) return;
                await tester.runAsync(() async {
                  // Inspect existing root layer without adding a rendering wrapper.
                  final layer =
                      // ignore: invalid_use_of_protected_member
                      tester.binding.renderViews.single.layer! as OffsetLayer;
                  final image = await layer.toImage(rect, pixelRatio: 1);
                  try {
                    final rgba = (await image.toByteData(
                      format: ui.ImageByteFormat.rawRgba,
                    ))!.buffer.asUint8List();
                    final png = (await image.toByteData(
                      format: ui.ImageByteFormat.png,
                    ))!.buffer.asUint8List();
                    final name =
                        '$locale-${theme.name}-${width.toInt()}-$kind-scale${(scale * 10).round()}';
                    await File('$output/$name.png').writeAsBytes(png);
                    captures.add({
                      'name': name,
                      'geometry': [
                        rect.left,
                        rect.top,
                        rect.width,
                        rect.height,
                        image.width,
                        image.height,
                      ],
                      'rgbaSha256': sha256.convert(rgba).toString(),
                      'pngSha256': sha256.convert(png).toString(),
                      'observations': observations,
                    });
                  } finally {
                    image.dispose();
                  }
                });
              },
            );
          }
        }
      }
      testWidgets('selected geometry responsive trace $locale ${theme.name}', (
        tester,
      ) async {
        final f = await SelectedGeometryFixture.open(
          tester,
          locale: locale,
          theme: theme,
        );
        final original = resources(f);
        await f.input('Width', '42.');
        final field = tester.widget<TextField>(activeField(f, 'Width'));
        field.controller!.selection = const TextSelection(
          baseOffset: 1,
          extentOffset: 2,
        );
        final controller = field.controller;
        final focus = field.focusNode;
        final project = f.editor.state.project;
        final records = <Map<String, Object?>>[];
        void record(String phase) {
          final current = tester.widget<TextField>(activeField(f, 'Width'));
          sameResources(f, original);
          expect(identical(project, f.editor.state.project), isTrue);
          expect(tester.takeException(), isNull);
          records.add({
            'phase': phase,
            'width': tester.view.physicalSize.width,
            'drawerOpen': f.window.scaffoldKey.currentState!.isEndDrawerOpen,
            'selection': f.editor.state.selection.toList()..sort(),
            'fields': fields(f),
            'sameWidthController': identical(controller, current.controller),
            'sameWidthFocus': identical(focus, current.focusNode),
            'resourcesSame': true,
            'projectSame': true,
          });
        }

        record('wide-initial');
        for (final width in [1099.0, 1100.0, 560.0, 1360.0]) {
          tester.view.physicalSize = Size(width, 900);
          await f.settle();
          if (width < 1100 &&
              !f.window.scaffoldKey.currentState!.isEndDrawerOpen) {
            await f.base.tap(find.byIcon(Icons.tune));
          }
          record('resized-${width.toInt()}');
          if (width >= 1100 &&
              f.window.scaffoldKey.currentState!.isEndDrawerOpen) {
            await tester.runAsync(
              () => tester.tapAt(Offset(locale == 'ar' ? width - 20 : 20, 200)),
            );
            await f.settle();
            expect(f.window.scaffoldKey.currentState!.isEndDrawerOpen, isFalse);
            record('drawer-closed-${width.toInt()}');
          }
        }
        crossings.add({
          'name': '$locale-${theme.name}-resize',
          'records': records,
        });
      });
    }
  }
}
