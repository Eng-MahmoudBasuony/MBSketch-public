import 'support/legacy_demo_project.dart';

import 'dart:io';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/application/editor_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/l10n/app_strings.dart';
import 'package:mbsketch/features/editor/presentation/editor_window/editor_app.dart';
import 'package:mbsketch/app/bootstrap/mbsketch_app.dart';
import 'package:mbsketch/features/text_editing/presentation/text_editor/text_editor_dialog.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

Finder square(int color, double size) => find.byWidgetPredicate(
  (w) =>
      w is Container &&
      w.constraints?.maxWidth == size &&
      w.decoration is BoxDecoration &&
      (w.decoration as BoxDecoration).color == Color(color),
);

void main() {
  setUpAll(() async {
    for (final f in [
      ('Inter', 'assets/fonts/Inter-Regular.ttf'),
      ('Tajawal', 'assets/fonts/Tajawal-Regular.ttf'),
      ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
    ]) {
      await (FontLoader(f.$1)..addFont(rootBundle.load(f.$2))).load();
    }
  });
  for (final language in ['en', 'ar']) {
    for (final brightness in Brightness.values) {
      for (final width in [560.0, 1360.0]) {
        for (final stress in [false, true]) {
          testWidgets(
            'preset consumers $language ${brightness.name} $width stress=$stress',
            (tester) async {
              rootBundle.clear();
              final prefs = SharedPreferencesAsyncPlatform.instance;
              SharedPreferencesAsyncPlatform.instance =
                  InMemorySharedPreferencesAsync.withData({
                    'mbsketch.language': language,
                  });
              tester.view.physicalSize = Size(width, 900);
              tester.view.devicePixelRatio = 1;
              tester.platformDispatcher.textScaleFactorTestValue = stress
                  ? 1.2
                  : 1;
              addTearDown(
                tester.platformDispatcher.clearTextScaleFactorTestValue,
              );
              tester.platformDispatcher.platformBrightnessTestValue =
                  brightness;
              addTearDown(tester.view.resetPhysicalSize);
              addTearDown(tester.view.resetDevicePixelRatio);
              addTearDown(
                tester.platformDispatcher.clearPlatformBrightnessTestValue,
              );
              addTearDown(() async {
                await tester.pumpWidget(const SizedBox());
                SharedPreferencesAsyncPlatform.instance = prefs;
              });
              final boundary = GlobalKey();
              await tester.pumpWidget(
                RepaintBoundary(
                  key: boundary,
                  child: const MBSketchApp(
                    demoProjectBuilder: legacyDemoProject,
                    showDemo: true,
                  ),
                ),
              );
              final dynamic window = tester.state(find.byType(EditorWindow));
              final EditorCubit editor = window.editor;
              Future<void> settle() async {
                await tester.pump(const Duration(milliseconds: 300));
                await (() async {
                  for (var i = 0; i < 300; i++) {
                    await tester.runAsync(
                      () => Future<void>.delayed(
                        const Duration(milliseconds: 10),
                      ),
                    );
                    await tester.pump(const Duration(milliseconds: 30));
                    final dialogs = find.byType(TextEditorDialog);
                    final dynamic dialog = dialogs.evaluate().isEmpty
                        ? null
                        : tester.state(dialogs);
                    if (!editor.state.busy &&
                        window.ready == true &&
                        (dialog == null || !dialog.cubit.state.busy)) {
                      break;
                    }
                  }
                })();
                if (find.byType(TextEditorDialog).evaluate().isNotEmpty) {
                  final dynamic dialog = tester.state(
                    find.byType(TextEditorDialog),
                  );
                  expect(dialog.cubit.state.busy, false);
                }
                await tester.pumpAndSettle();
              }

              await settle();
              Future<void> capture(String stage) async {
                final dir = Platform.environment['MBSKETCH_SWATCH_CAPTURE'];
                if (dir == null) return;
                // Optional visual-only pass compares the same unfocused state;
                // positive focus/keyboard coverage runs separately.
                if (Platform.environment['MBSKETCH_SWATCH_NEUTRAL_CAPTURE'] ==
                    'true') {
                  FocusManager.instance.primaryFocus?.unfocus();
                  await tester.pumpAndSettle();
                }
                await tester.runAsync(() async {
                  final image =
                      await (boundary.currentContext!.findRenderObject()
                              as RenderRepaintBoundary)
                          .toImage();
                  try {
                    final bytes = await image.toByteData(
                      format: ui.ImageByteFormat.png,
                    );
                    final file = File(
                      '$dir/$language-${brightness.name}-${width.toInt()}-${stress ? 'stress' : 'normal'}-$stage.png',
                    );
                    await file.parent.create(recursive: true);
                    await file.writeAsBytes(bytes!.buffer.asUint8List());
                  } finally {
                    image.dispose();
                  }
                });
              }

              String tr(String s) =>
                  language == 'ar' ? arabicStrings[s] ?? s : s;
              editor.load(
                editor.state.project.copyWith(
                  settings: editor.state.project.settings.copyWith(
                    boardBackground: BoardBackground.solid,
                  ),
                ),
              );
              await settle();
              final before = editor.state.project;
              var operation = window.projectSettings() as Future<void>;
              await settle();
              expect(
                square(0xff555555, 24),
                findsNothing,
              ); // graphite remains stroke-only, outside the background section
              expect(square(0xffe53935, 24), findsOneWidget);
              final redBackground = square(0xffe53935, 24).first;
              await tester.ensureVisible(redBackground);
              await tester.pumpAndSettle();
              expect(tester.getSize(redBackground), const Size(24, 24));
              await tester.tap(redBackground);
              await tester.pumpAndSettle();
              final bg =
                  tester.widget<Container>(redBackground).decoration
                      as BoxDecoration;
              expect(bg.borderRadius, BorderRadius.circular(3));
              expect((bg.border as Border).top.width, 3);
              expect(
                find.descendant(
                  of: redBackground,
                  matching: find.byIcon(Icons.check),
                ),
                findsNothing,
              );
              expect(editor.state.project, same(before));
              await capture('background-red');
              await tester.tap(find.text(tr('Drawing and pen')));
              await tester.pumpAndSettle();
              final graphite = square(0xff555555, 24);
              await tester.ensureVisible(graphite);
              await tester.pumpAndSettle();
              Focus.of(tester.element(graphite)).requestFocus();
              await tester.pumpAndSettle();
              await tester.runAsync(
                () async => tester.sendKeyEvent(LogicalKeyboardKey.enter),
              );
              await tester.pumpAndSettle();
              expect(
                ((tester.widget<Container>(graphite).decoration
                                as BoxDecoration)
                            .border
                        as Border)
                    .top
                    .width,
                3,
              );
              expect(find.byTooltip(tr('Graphite pencil')), findsOneWidget);
              await capture('stroke-graphite');
              await tester.tap(find.text(tr('Cancel')).last);
              await settle();
              await operation;
              expect(editor.state.project, same(before));
              operation = window.projectSettings() as Future<void>;
              await settle();
              await tester.tap(find.text(tr('Drawing and pen')));
              await tester.pumpAndSettle();
              await tester.ensureVisible(square(0xff555555, 24));
              await tester.pumpAndSettle();
              await tester.tap(square(0xff555555, 24));
              await tester.tap(find.text(tr('Save changes')).last);
              await settle();
              await operation;
              expect(editor.state.project.settings.strokeColor, 0xff555555);
              editor.undo();
              expect(editor.state.project, same(before));
              editor.redo();
              expect(editor.state.project.settings.strokeColor, 0xff555555);
              await settle();
              final originalText = Graphic(
                text: stress
                    ? 'نص عربي طويل للتحقق من بقاء المسودة English long text draft across resize'
                    : 'عربي English',
                color: 0xff000000,
                formatRuns: const [
                  TextFormatRun(start: 0, length: 4, bold: true),
                ],
              );
              editor.add(originalText);
              await settle();
              final textBefore = editor.state.project;
              operation = window.textEditor(originalText) as Future<void>;
              await settle();
              final swatch = square(0xffffffff, 36);
              await tester.ensureVisible(swatch);
              await tester.pumpAndSettle();
              await tester.tap(swatch);
              await settle();
              final dynamic dialog = tester.state(
                find.byType(TextEditorDialog),
              );
              expect(dialog.cubit.state.graphic.color, 0xffffffff);
              expect(
                dialog.cubit.state.graphic.formatRuns,
                originalText.formatRuns,
              );
              expect(tester.getSize(swatch), const Size(36, 36));
              expect(
                (tester.widget<Container>(swatch).decoration as BoxDecoration)
                    .borderRadius,
                BorderRadius.circular(8),
              );
              final check = tester.widget<Icon>(
                find.descendant(of: swatch, matching: find.byIcon(Icons.check)),
              );
              expect(check.size, 18);
              expect(check.color, Colors.black);
              final sem = tester.widget<Semantics>(
                find.byWidgetPredicate(
                  (w) => w is Semantics && w.properties.label == '#ffffff',
                ),
              );
              expect(sem.properties.selected, true);
              expect(sem.properties.button, true);
              Focus.of(tester.element(square(0xff000000, 36))).requestFocus();
              await tester.pumpAndSettle();
              await tester.runAsync(
                () async => tester.sendKeyEvent(LogicalKeyboardKey.enter),
              );
              await settle();
              expect(dialog.cubit.state.graphic.color, 0xff000000);
              expect(
                tester
                    .widget<Icon>(
                      find.descendant(
                        of: square(0xff000000, 36),
                        matching: find.byIcon(Icons.check),
                      ),
                    )
                    .color,
                Colors.white,
              );
              await capture('text-black-focused');
              if (stress) {
                final element = tester.element(square(0xff000000, 36));
                final focus = Focus.of(element);
                final beforeDraft = dialog.cubit.state.graphic;
                final resources = window.art;
                final textController = dialog.text;
                final sizeController = dialog.size;
                final focusTrace = <Map<String, Object?>>[];
                for (final resized in [800.0, 1360.0, 560.0, width]) {
                  tester.view.physicalSize = Size(resized, 900);
                  await settle();
                  expect(dialog.cubit.state.graphic, same(beforeDraft));
                  final currentFocus = Focus.of(
                    tester.element(square(0xff000000, 36)),
                  );
                  // Record baseline responsive focus reconstruction separately;
                  // token extraction must preserve this trace, not silently fix it.
                  focusTrace.add({
                    'width': resized,
                    'sameSwatchFocus': identical(currentFocus, focus),
                    'swatchHasFocus': currentFocus.hasFocus,
                  });
                  expect(dialog.text, same(textController));
                  expect(dialog.size, same(sizeController));
                  expect(window.art, same(resources));
                  expect(window.editor, same(editor));
                  expect(editor.state.project, same(textBefore));
                  expect(tester.takeException(), isNull);
                  await capture('text-resize-${resized.toInt()}');
                }
                final captureDir =
                    Platform.environment['MBSKETCH_SWATCH_CAPTURE'];
                if (captureDir != null) {
                  await tester.runAsync(() async {
                    await File(
                      '$captureDir/$language-${brightness.name}-${width.toInt()}-focus.json',
                    ).writeAsString(jsonEncode(focusTrace));
                  });
                }
              }

              await tester.tap(find.text(tr('Cancel')).last);
              await settle();
              await operation;
              expect(editor.state.project, same(textBefore));
              operation = window.textEditor(originalText) as Future<void>;
              await settle();
              await tester.ensureVisible(square(0xffffffff, 36));
              await tester.pumpAndSettle();
              await tester.tap(square(0xffffffff, 36));
              await settle();
              await tester.tap(
                find.descendant(
                  of: find.byType(TextEditorDialog),
                  matching: find.byType(FilledButton),
                ),
              );
              await settle();
              await operation;
              expect(editor.state.scene.graphics.last.color, 0xffffffff);
              expect(
                editor.state.scene.graphics.last.formatRuns,
                originalText.formatRuns,
              );
              editor.undo();
              expect(editor.state.project, same(textBefore));
              editor.redo();
              expect(editor.state.scene.graphics.last.color, 0xffffffff);
              await settle();
              expect(tester.takeException(), isNull);
            },
          );
        }
      }
    }
  }
}
