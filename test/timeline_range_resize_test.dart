import 'support/arb_catalog.dart';

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart' hide Transition;
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/segment_preview/presentation/preview_range/preview_range_dialog.dart';
import 'package:mbsketch/features/timeline_view/presentation/timeline/timeline_panel.dart';
import 'package:mbsketch/features/timeline_view/presentation/timeline/timeline_view_cubit.dart';
import 'package:mbsketch/features/timeline_view/presentation/timeline/timeline_time_label.dart';
import 'package:mbsketch/features/editor/presentation/editor_window/editor_app.dart';
import 'package:mbsketch/app/bootstrap/mbsketch_app.dart';
import 'package:mbsketch/features/timeline_view/presentation/timeline/widgets/timeline_strip.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

// Debug layout and input checks complement native Profile resize measurements.
// Derived from the unchanged range workflow; no previous case is removed.
void main() {
  setUpAll(() async {
    for (final font in [
      ('Inter', 'assets/fonts/Inter-Regular.ttf'),
      ('Tajawal', 'assets/fonts/Tajawal-Regular.ttf'),
      ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
    ]) {
      await (FontLoader(font.$1)..addFont(rootBundle.load(font.$2))).load();
    }
  });
  for (final locale in ['en', 'ar']) {
    for (final brightness in Brightness.values) {
      for (final sceneCount in [2, 80]) {
        const width = 1360.0;
        testWidgets(
          'range resize $locale ${brightness.name} $sceneCount scenes',
          (tester) async {
            rootBundle.clear();
            final oldPrefs = SharedPreferencesAsyncPlatform.instance;
            tester.view.physicalSize = Size(width, 820);
            tester.view.devicePixelRatio = 1;
            tester.platformDispatcher.platformBrightnessTestValue = brightness;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);
            addTearDown(
              tester.platformDispatcher.clearPlatformBrightnessTestValue,
            );
            addTearDown(() async {
              await tester.pumpWidget(const SizedBox());
              SharedPreferencesAsyncPlatform.instance = oldPrefs;
            });
            final project = DoodleProject(
              title: 'W1.1 resize QA $sceneCount',
              scenes: [
                Scene(
                  name: 'مشهد طويل · Long scene',
                  graphics: [
                    Graphic(
                      id: 'range-target',
                      name: 'نطاق اختبار طويل · A long range name',
                      duration: 5,
                      width: 100,
                      height: 80,
                      svg: '<svg width="100" height="80"><path d="M10 10L90 70" fill="none" stroke="blue" stroke-width="4"/></svg>',
                    ),
                  ],
                ),
                for (var i = 1; i < sceneCount; i++)
                  Scene(
                    name: 'مشهد طويل $i · Long scene $i',
                    holdDuration: 3,
                    graphics: [
                      for (var g = 0; g < 6; g++)
                        Graphic(
                          id: 'resize-$i-$g',
                          name: 'عنصر $g · Element $g',
                          duration: .5,
                          width: 100,
                          height: 80,
                          svg: '<svg width="100" height="80"><path d="M10 10L90 70" fill="none" stroke="blue" stroke-width="4"/></svg>',
                        ),
                    ],
                  ),
              ],
            );
            SharedPreferencesAsyncPlatform.instance =
                InMemorySharedPreferencesAsync.withData({
                  'opendoodler.recent': jsonEncode([project.toJson()]),
                  'mbsketch.language': locale,
                });
            final boundary = GlobalKey();
            await tester.pumpWidget(
              RepaintBoundary(key: boundary, child: const MBSketchApp()),
            );
            Future<void> settle() async {
              await (() async {
                for (var i = 0; i < 12; i++) {
                  await tester.runAsync(
                    () =>
                        Future<void>.delayed(const Duration(milliseconds: 30)),
                  );
                  await tester.pump();
                }
              })();
              await tester.pumpAndSettle();
            }

            await (() async {
              for (
                var i = 0;
                i < 120 && find.text(project.title).evaluate().isEmpty;
                i++
              ) {
                await tester.runAsync(
                  () => Future<void>.delayed(const Duration(milliseconds: 50)),
                );
                await tester.pump(const Duration(milliseconds: 50));
              }
            })();
            await tester.ensureVisible(find.text(project.title));
            await tester.pumpAndSettle();
            await tester.tap(find.text(project.title));
            await settle();
            final editor = tester
                .widget<BlocBuilder<EditorCubit, EditorState>>(
                  find.byWidgetPredicate(
                    (w) => w is BlocBuilder<EditorCubit, EditorState>,
                  ),
                )
                .bloc!;
            final dynamic window = tester.state(find.byType(EditorWindow));
            final scope = window.playbackScope;
            final audio = window.audio;
            final clock = window.previewTime;
            final original = editor.state.project;
            editor.saved();
            String tr(String s) =>
                locale == 'ar' ? arbArabicStrings[s] ?? s : s;
            TimelineStrip strip() =>
                tester.widget<TimelineStrip>(find.byType(TimelineStrip));
            TimelinePanel panel() =>
                tester.widget<TimelinePanel>(find.byType(TimelinePanel));
            Future<void> capture(String stage) async {
              final dir = Platform.environment['MBSKETCH_RANGE_CAPTURE'];
              if (dir == null) return;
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
                    '$dir/$locale-${brightness.name}-${width.toInt()}-$stage.png',
                  );
                  await file.parent.create(recursive: true);
                  await file.writeAsBytes(bytes!.buffer.asUint8List());
                } finally {
                  image.dispose();
                }
              });
            }

            expect(find.text(tr('Adjust preview range')), findsNothing);
            await tester.tap(
              find.descendant(
                of: find.byType(TimelinePanel),
                matching: find.byType(Checkbox),
              ),
            );
            await tester.pumpAndSettle();
            expect(scope.state.loop, true);
            expect(strip().previewRange!.loop, true);
            panel().onScopeChanged!(TimelineFit.selection);
            await tester.pumpAndSettle();
            expect(
              tester
                  .widget<Checkbox>(
                    find.descendant(
                      of: find.byType(TimelinePanel),
                      matching: find.byType(Checkbox),
                    ),
                  )
                  .onChanged,
              isNull,
            );
            expect(
              tester
                  .widget<TextButton>(
                    find.widgetWithText(TextButton, tr('Adjust preview range')),
                  )
                  .onPressed,
              isNull,
            );
            editor.select('range-target');
            await settle();
            expect(strip().previewRange, isNotNull);
            for (final label in [
              timelineTimeLabel(strip().previewRange!.start),
              timelineTimeLabel(strip().previewRange!.end),
            ]) {
              expect(find.text(label), findsWidgets);
            }
            for (final resized in [
              1360.0,
              1120.0,
              1100.0,
              1080.0,
              640.0,
              600.0,
              560.0,
              600.0,
              640.0,
              1080.0,
              1100.0,
              1120.0,
              1360.0,
            ]) {
              tester.view.physicalSize = Size(resized, 820);
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull);
              expect(window.playbackScope, same(scope));
              expect(scope.state.loop, true);
              await capture('scenes-$sceneCount-controls-${resized.toInt()}');
            }
            final initialRange = scope.state.range;
            await tester.tap(find.text(tr('Adjust preview range')));
            await tester.pumpAndSettle();
            final dialogState = tester.state(find.byType(PreviewRangeDialog));
            final fields = find.descendant(
              of: find.byType(PreviewRangeDialog),
              matching: find.byType(TextFormField),
            );
            final controller = tester
                .widget<TextFormField>(fields.first)
                .controller!;
            await tester.enterText(fields.first, '0.375');
            final editable = find.descendant(
              of: fields.first,
              matching: find.byType(EditableText),
            );
            final focus = tester.widget<EditableText>(editable).focusNode;
            expect(focus.hasFocus, true);
            for (final resized in [
              1360.0,
              1120.0,
              1100.0,
              1080.0,
              640.0,
              600.0,
              560.0,
              600.0,
              640.0,
              1080.0,
              1100.0,
              1120.0,
              width,
            ]) {
              tester.view.physicalSize = Size(resized, 820);
              await tester.pumpAndSettle();
              expect(
                tester.state(find.byType(PreviewRangeDialog)),
                same(dialogState),
              );
              expect(
                tester.widget<TextFormField>(fields.first).controller,
                same(controller),
              );
              expect(controller.text, '0.375');
              expect(focus.hasFocus, true);
              expect(window.playbackScope, same(scope));
              expect(window.audio, same(audio));
              expect(window.previewTime, same(clock));
              expect(tester.takeException(), isNull);
              await capture('scenes-$sceneCount-draft-${resized.toInt()}');
            }

            await tester.sendKeyEvent(LogicalKeyboardKey.escape);
            await tester.pumpAndSettle();
            expect(find.byType(PreviewRangeDialog), findsNothing);
            expect(scope.state.range, same(initialRange));
            await tester.tap(find.text(tr('Adjust preview range')));
            await tester.pumpAndSettle();
            await tester.enterText(fields.first, '0.50');
            await tester.enterText(fields.at(1), '2.50');
            await tester.tap(find.text(tr('Preview')).last);
            await tester.pumpAndSettle();
            expect(scope.state.range.start, .5);
            expect(scope.state.range.end, 2.5);
            expect(strip().previewRange!.start, .5);
            strip().onSeek!(1.5);
            await tester.pumpAndSettle();
            expect(clock.value, 1.5);
            expect(editor.state.project, same(original));
            expect(editor.dirty, false);
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  }
}
