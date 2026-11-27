// Headless actual-consumer captures; output is optional and always a fresh group.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'library_sidebar_workflow_test.dart' show LibrarySidebarFixture;
import 'selected_geometry_workflow_test.dart' show SelectedGeometryFixture;

void main() {
  final output = Platform.environment['MBSKETCH_REMAINDER_CAPTURE'];
  final captures = <Map<String, Object?>>[];
  final crossings = <Map<String, Object?>>[];
  setUpAll(() async {
    await SelectedGeometryFixture.fonts();
    await (FontLoader(
      'Outfit',
    )..addFont(rootBundle.load('assets/fonts/Outfit.ttf'))).load();
    if (output != null) {
      if (Directory(output).existsSync()) {
        throw StateError('Fresh remainder capture group required');
      }
      Directory(output).createSync(recursive: true);
    }
  });
  tearDownAll(() async {
    if (output == null) return;
    final fonts = <String, String>{};
    for (final path in [
      'assets/fonts/Inter-Regular.ttf',
      'assets/fonts/Tajawal-Regular.ttf',
      'fonts/MaterialIcons-Regular.otf',
      'assets/fonts/Outfit.ttf',
    ]) {
      final bytes = await rootBundle.load(path);
      fonts[path] = sha256.convert(bytes.buffer.asUint8List()).toString();
    }
    await File('$output/manifest.json').writeAsString(
      jsonEncode({
        'protocol': 'actual LayerTiming Row and Templates ListView; existing root layer; headless only',
        'viewportHeight': 900,
        'dpr': 1,
        'fonts': fonts,
        'captures': captures,
        'crossings': crossings,
      }),
    );
  });
  Future<void> shot(
    WidgetTester tester,
    String name,
    Rect rect,
    Map<String, Object?> observation,
  ) async {
    expect(tester.takeException(), isNull);
    final entry = <String, Object?>{
      'name': name,
      'rect': [rect.left, rect.top, rect.width, rect.height],
      'observations': observation,
    };
    if (output != null) {
      await tester.runAsync(() async {
        // Read the existing test root layer without adding a production wrapper.
        // ignore: invalid_use_of_protected_member
        final layer = tester.binding.renderViews.single.layer! as OffsetLayer;
        final image = await layer.toImage(rect, pixelRatio: 1);
        try {
          final png = (await image.toByteData(format: ui.ImageByteFormat.png))!
              .buffer
              .asUint8List();
          final rgba = (await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          ))!.buffer.asUint8List();
          await File('$output/$name.png').writeAsBytes(png);
          entry.addAll({
            'pngSha256': sha256.convert(png).toString(),
            'rgbaSha256': sha256.convert(rgba).toString(),
            'width': image.width,
            'height': image.height,
          });
        } finally {
          image.dispose();
        }
      });
    }
    captures.add(entry);
  }

  Rect timingRect(SelectedGeometryFixture f) {
    final a = f.tester.getRect(f.field('Delay (s)'));
    final b = f.tester.getRect(f.field('Duration (s)'));
    final union = a.expandToInclude(b);
    return Rect.fromLTRB(
      union.left - 3,
      union.top - 12,
      union.right + 3,
      union.bottom + 12,
    );
  }

  Map<String, Object?> fields(SelectedGeometryFixture f) => {
    for (final label in ['Delay (s)', 'Duration (s)'])
      label: () {
        final widget = f.inputWidget(label);
        final render = f.tester.renderObject<RenderBox>(f.field(label));
        final rect = f.tester.getRect(f.field(label));
        return {
          'rect': [rect.left, rect.top, rect.width, rect.height],
          'constraints': render.constraints.toString(),
          'text': widget.controller!.text,
          'focus': widget.focusNode!.hasFocus,
          'base': widget.controller!.selection.baseOffset,
          'extent': widget.controller!.selection.extentOffset,
          'direction': widget.textDirection.toString(),
        };
      }(),
  };
  for (final locale in ['en', 'ar']) {
    for (final theme in [ThemeMode.light, ThemeMode.dark]) {
      for (final width in [560.0, 1360.0]) {
        for (final scale in [1.0, 1.2]) {
          final suffix = '$locale-${theme.name}-${width.round()}-$scale';
          testWidgets('remainder timing $suffix', (tester) async {
            final f = await SelectedGeometryFixture.open(
              tester,
              locale: locale,
              theme: theme,
              width: width,
              textScale: scale,
              timing: true,
            );
            f.editor.updateGraphic(
              f.value().copyWith(
                name: 'Timing long name with details اسم طويل لاختبار الأبعاد',
                delay: 1.25,
                duration: 12.5,
              ),
            );
            await f.settle();
            await tester.ensureVisible(f.field('Delay (s)'));
            await f.settle();
            final list = find.byKey(const ValueKey('layer-inspector-scroll'));
            final bounds = tester.getRect(list);
            for (final label in ['Delay (s)', 'Duration (s)']) {
              final r = tester.getRect(f.field(label));
              expect(bounds.contains(r.topLeft), isTrue);
              expect(r.bottom <= bounds.bottom, isTrue);
              expect(r.right <= bounds.right, isTrue);
            }
            final crop = timingRect(f);
            for (final label in ['Delay (s)', 'Duration (s)']) {
              final text = f.inputWidget(label).decoration!.labelText!;
              final labelFinder = find.descendant(
                of: f.field(label),
                matching: find.byWidgetPredicate(
                  (widget) =>
                      widget is RichText && widget.text.toPlainText() == text,
                ),
              );
              expect(labelFinder, findsOneWidget);
              final render = tester.renderObject<RenderBox>(labelFinder);
              final start = render.localToGlobal(Offset.zero);
              final end = render.localToGlobal(
                Offset(render.size.width, render.size.height),
              );
              expect(
                crop.contains(start),
                isTrue,
                reason: '$label floating label top',
              );
              expect(
                end.dx <= crop.right && end.dy <= crop.bottom,
                isTrue,
                reason: '$label floating label bottom',
              );
            }
            await shot(tester, 'timing-$suffix', crop, fields(f));
          });
          testWidgets('remainder templates $suffix', (tester) async {
            final f = await LibrarySidebarFixture.open(
              tester,
              locale: locale,
              theme: theme,
              width: width,
              textScale: scale,
            );
            await f.library.renameTemplate(
              'saved-template',
              'Saved Template with very long name قالب طويل لاختبار الواجهة',
            );
            await f.tab('Templates');
            final tile = find.widgetWithText(
              ListTile,
              'Saved Template with very long name قالب طويل لاختبار الواجهة',
            );
            final list = find.byType(ListView);
            expect(list, findsOneWidget);
            await shot(tester, 'templates-all-$suffix', tester.getRect(list), {
              'filter': f.window.filter,
              'tab': f.window.libraryTab,
            });
            final scrollable = find
                .descendant(of: list, matching: find.byType(Scrollable))
                .first;
            await tester.scrollUntilVisible(tile, 100, scrollable: scrollable);
            await f.settle();
            await shot(
              tester,
              'templates-bottom-$suffix',
              tester.getRect(list),
              {'filter': f.window.filter, 'tab': f.window.libraryTab},
            );
            await f.query('Saved Template');
            expect(tile, findsOneWidget);
            await shot(
              tester,
              'templates-filtered-$suffix',
              tester.getRect(list),
              {'filter': f.window.filter, 'tab': f.window.libraryTab},
            );
          });
        }
      }
      testWidgets('timing crossing $locale ${theme.name}', (tester) async {
        final f = await SelectedGeometryFixture.open(
          tester,
          locale: locale,
          theme: theme,
          timing: true,
        );
        final resources = [
          f.window.editor,
          f.window.art,
          f.window.audio,
          f.window.playbackScope,
          f.window.previewTime,
          f.window.ticker,
          f.window.transform,
        ];
        await f.input('Delay (s)', '2.');
        final original = f.inputWidget('Delay (s)');
        final project = f.editor.state.project;
        final states = <Map<String, Object?>>[];
        for (final width in [1099.0, 1100.0, 560.0, 1360.0]) {
          tester.view.physicalSize = Size(width, 900);
          await f.settle();
          if (width < 1100 &&
              f.window.scaffoldKey.currentState.isEndDrawerOpen != true) {
            f.window.scaffoldKey.currentState.openEndDrawer();
            await f.settle();
          }
          final activeDrawer =
              f.window.scaffoldKey.currentState.isEndDrawerOpen == true;
          final drawer = find.byType(Drawer);
          final target = activeDrawer
              ? find.descendant(of: drawer, matching: f.field('Delay (s)'))
              : f.field('Delay (s)');
          final input = tester.widget<TextField>(target);
          final now = [
            f.window.editor,
            f.window.art,
            f.window.audio,
            f.window.playbackScope,
            f.window.previewTime,
            f.window.ticker,
            f.window.transform,
          ];
          for (var i = 0; i < resources.length; i++) {
            expect(now[i], same(resources[i]));
          }
          expect(f.editor.state.project, same(project));
          states.add({
            'width': width,
            'drawer': activeDrawer,
            'controllerSame': identical(input.controller, original.controller),
            'focusSame': identical(input.focusNode, original.focusNode),
            'text': input.controller!.text,
            'hasFocus': input.focusNode!.hasFocus,
            'base': input.controller!.selection.baseOffset,
            'extent': input.controller!.selection.extentOffset,
            'selection': f.editor.state.selection.toList()..sort(),
            'resourcesSame': true,
            'projectSame': true,
          });
          expect(tester.takeException(), isNull);
        }
        crossings.add({
          'locale': locale,
          'theme': theme.name,
          'states': states,
        });
      });
    }
  }
}
