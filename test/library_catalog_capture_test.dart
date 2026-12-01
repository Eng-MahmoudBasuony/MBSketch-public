// QA-only matched captures of the actual EditorWindow library consumers.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mbsketch/features/library/presentation/library_manager/widgets/paged_library_grid.dart';

import 'library_sidebar_workflow_test.dart' show LibrarySidebarFixture;

void main() {
  setUpAll(LibrarySidebarFixture.fonts);
  const widths = [560.0, 1360.0];
  const scales = [1.0, 1.2];
  final captures = <Map<String, Object?>>[];
  final crossings = <Map<String, Object?>>[];
  final output = Platform.environment['MBSKETCH_LIBRARY_CAPTURE'];
  setUpAll(() async {
    if (output != null && await Directory(output).exists()) {
      throw StateError(
        'Fresh capture directory required; preserve prior attempt',
      );
    }
    if (output != null) await Directory(output).create(recursive: true);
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
      'lib/features/library/presentation/library_manager/widgets/paged_library_grid.dart',
      'test/library_sidebar_workflow_test.dart',
      'test/library_catalog_capture_test.dart',
    ]) {
      source[path] = sha256.convert(await File(path).readAsBytes()).toString();
    }
    await File('$output/capture-manifest.json').writeAsString(
      const JsonEncoder.withIndent('  ').convert({
        'protocol': 'Actual EditorWindow visible catalog crop; headless Flutter test; no native input or performance measurement',
        'dpr': 1,
        'fonts': fonts,
        'matrix': {
          'locales': ['en', 'ar'],
          'themes': ['light', 'dark'],
          'widths': widths,
          'height': 900,
          'textScales': scales,
          'stages': ['shapes', 'graphics', 'saved-alpha', 'saved-long'],
        },
        'sourceHashes': source,
        'captures': captures,
        'crossings': crossings,
      }),
    );
  });

  for (final locale in ['en', 'ar']) {
    for (final theme in [ThemeMode.light, ThemeMode.dark]) {
      for (final width in widths) {
        for (final scale in scales) {
          testWidgets(
            'library catalog capture $locale ${theme.name} $width $scale',
            (tester) async {
              final f = await LibrarySidebarFixture.open(
                tester,
                locale: locale,
                theme: theme,
                width: width,
                textScale: scale,
              );
              final editor = f.window.editor;
              final art = f.window.art;
              final drawing = f.window.drawing;
              final scope = f.window.playbackScope;
              final project = f.editor.state.project;
              Future<void> capture(String stage) async {
                await f.settle();
                expect(f.grid, findsOneWidget);
                expect(
                  tester.takeException(),
                  isNull,
                  reason: '$stage framework/overflow exception',
                );
                expect(identical(f.window.editor, editor), isTrue);
                expect(identical(f.window.art, art), isTrue);
                expect(identical(f.window.drawing, drawing), isTrue);
                expect(identical(f.window.playbackScope, scope), isTrue);
                expect(identical(f.editor.state.project, project), isTrue);
                final rect = tester.getRect(f.grid);
                expect(rect.width, width < 1100 ? 300 : 280);
                expect(rect.height, greaterThan(0));
                final editable = tester.widget<EditableText>(
                  find.descendant(
                    of: f.search,
                    matching: find.byType(EditableText),
                  ),
                );
                final name =
                    '$locale-${theme.name}-${width.toInt()}-scale${(scale * 10).round()}-$stage';
                final observations = <String, Object?>{
                  'filter': f.window.filter as String,
                  'tab': f.window.libraryTab as int,
                  'query': f.library.state.graphicsQuery,
                  'itemCount': tester
                      .widget<PagedLibraryGrid>(f.grid)
                      .itemCount,
                  'visibleCount': f.visibleCount,
                  'draft': editable.controller.text,
                  'selectionBase': editable.controller.selection.baseOffset,
                  'selectionExtent': editable.controller.selection.extentOffset,
                  'searchHasFocus': editable.focusNode.hasFocus,
                  'consumer': width < 1100 ? 'drawer300' : 'sidebar280',
                };
                if (output == null) return;
                await tester.runAsync(() async {
                  // QA reads the existing root layer to avoid inserting a
                  // RepaintBoundary that would alter the production tree.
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
                    final file = File('$output/$name.png');
                    if (await file.exists()) {
                      throw StateError('Capture overwrite refused');
                    }
                    await file.writeAsBytes(png);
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
              }

              await capture('shapes');
              await f.tab('Graphics');
              await f.until(() => !f.library.state.busy);
              await capture('graphics');
              await f.query('Saved Alpha');
              await capture('saved-alpha');
              await f.query('extraordinarily');
              expect(f.visibleCount, 1);
              await capture('saved-long');
            },
          );
        }
      }
    }
  }
  for (final locale in ['en', 'ar']) {
    for (final theme in [ThemeMode.light, ThemeMode.dark]) {
      testWidgets('library actual responsive trace $locale ${theme.name}', (
        tester,
      ) async {
        final f = await LibrarySidebarFixture.open(
          tester,
          locale: locale,
          theme: theme,
        );
        final resources = [
          f.window.editor,
          f.window.store,
          f.window.audio,
          f.window.art,
          f.window.drawing,
          f.window.playbackScope,
          f.window.transform,
          f.window.previewTime,
          f.window.ticker,
        ];
        final project = f.editor.state.project;
        await f.tab('Graphics');
        await f.query('Saved');
        await f.tap(
          find.ancestor(
            of: find.descendant(
              of: f.grid,
              matching: find.byIcon(Icons.expand_more),
            ),
            matching: find.byType(TextButton),
          ),
        );
        await f.until(() => f.library.state.graphics.length == 40);
        final editable = tester.widget<EditableText>(
          find.descendant(of: f.search, matching: find.byType(EditableText)),
        );
        editable.controller.selection = const TextSelection(
          baseOffset: 0,
          extentOffset: 3,
        );
        final records = <Map<String, Object?>>[];
        void record(String phase) {
          final open = f.window.scaffoldKey.currentState!.isDrawerOpen as bool;
          final grid = open
              ? find.descendant(
                  of: find.byType(Drawer),
                  matching: find.byType(PagedLibraryGrid),
                )
              : f.grid;
          final search = open
              ? find.descendant(of: find.byType(Drawer), matching: f.search)
              : f.search;
          expect(grid, findsOneWidget);
          expect(search, findsOneWidget);
          final text = tester.widget<EditableText>(
            find.descendant(of: search, matching: find.byType(EditableText)),
          );
          final gridView = find.descendant(
            of: grid,
            matching: find.byType(GridView),
          );
          final batch = tester.element(gridView).read<LibraryBatchCubit>();
          final current = [
            f.window.editor,
            f.window.store,
            f.window.audio,
            f.window.art,
            f.window.drawing,
            f.window.playbackScope,
            f.window.transform,
            f.window.previewTime,
            f.window.ticker,
          ];
          for (var i = 0; i < resources.length; i++) {
            expect(identical(resources[i], current[i]), isTrue);
          }
          expect(identical(f.editor.state.project, project), isTrue);
          expect(
            tester.takeException(),
            isNull,
            reason: 'Responsive $phase exception',
          );
          records.add({
            'phase': phase,
            'width': tester.view.physicalSize.width,
            'drawerOpen': open,
            'globalCatalogCount': f.grid.evaluate().length,
            'filter': f.window.filter as String,
            'tab': f.window.libraryTab as int,
            'query': f.library.state.graphicsQuery,
            'libraryCount': f.library.state.graphics.length,
            'batchVisible': batch.state.visible,
            'gridKey': tester.widget<PagedLibraryGrid>(grid).key.toString(),
            'draft': text.controller.text,
            'selectionBase': text.controller.selection.baseOffset,
            'selectionExtent': text.controller.selection.extentOffset,
            'hasFocus': text.focusNode.hasFocus,
            'resourcesSame': true,
            'projectSame': true,
          });
        }

        record('wide-initial');
        for (final width in [1099.0, 1100.0, 560.0, 1360.0]) {
          tester.view.physicalSize = Size(width, 900);
          await f.settle();
          if (width < 1100 &&
              !f.window.scaffoldKey.currentState!.isDrawerOpen) {
            await f.tap(find.byTooltip(f.label('Library')));
          }
          record('resized-${width.toInt()}');
          if (width >= 1100 &&
              f.window.scaffoldKey.currentState!.isDrawerOpen) {
            // Ordinary scrim click closes the retained Drawer; no focus restore.
            await tester.runAsync(
              () => tester.tapAt(Offset(locale == 'ar' ? 20 : width - 20, 200)),
            );
            await f.settle();
            expect(f.window.scaffoldKey.currentState!.isDrawerOpen, isFalse);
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
