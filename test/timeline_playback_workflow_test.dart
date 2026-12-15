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
import 'package:mbsketch/features/focus/domain/focus_effect.dart';
import 'package:mbsketch/features/timeline_view/presentation/timeline/timeline_panel.dart';
import 'package:mbsketch/features/timeline_view/presentation/timeline/timeline_view_cubit.dart';
import 'package:mbsketch/app/bootstrap/mbsketch_app.dart';
import 'package:mbsketch/features/timeline_view/presentation/timeline/widgets/timeline_strip.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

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
  for (final config in [('en', 1360.0), ('ar', 800.0), ('en', 400.0)]) {
    testWidgets(
      'main playback intent survives display changes ${config.$1} ${config.$2}',
      (tester) async {
        rootBundle.clear();
        final oldPrefs = SharedPreferencesAsyncPlatform.instance;
        tester.view.physicalSize = Size(config.$2, 1000);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        addTearDown(() async {
          await tester.pumpWidget(const SizedBox());
          SharedPreferencesAsyncPlatform.instance = oldPrefs;
        });
        Graphic graphic(String id, double duration) => Graphic(
          id: id,
          name: id,
          duration: duration,
          width: 100,
          height: 80,
          svg: '<svg width="100" height="80"><path d="M10 10L90 70" fill="none" stroke="blue" stroke-width="4"/></svg>',
        );
        final later = Scene(
          id: 'later',
          name: 'Later scene',
          graphics: [graphic('target', 4)],
          holdDuration: 3,
        );
        final settings = const ProjectSettings(
          transition: Transition.crossfade,
          transitionDuration: .5,
        );
        final project = DoodleProject(
          title: 'Playback scopes',
          settings: settings,
          scenes: [
            Scene(
              id: 'early',
              name: 'Early scene',
              graphics: [graphic('early', 3)],
              holdDuration: 5,
            ),
            later.copyWith(
              cameras: const FocusEffect(
                id: 'focus',
                targetId: 'target',
                start: 4,
              ).compile(later, settings),
            ),
          ],
        );
        SharedPreferencesAsyncPlatform.instance =
            InMemorySharedPreferencesAsync.withData({
              'opendoodler.recent': jsonEncode([project.toJson()]),
              'mbsketch.language': config.$1,
            });
        final shot = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(key: shot, child: const MBSketchApp()),
        );
        Future<void> settle() async {
          await (() async {
            for (var i = 0; i < 10; i++) {
              await tester.runAsync(
                () => Future<void>.delayed(const Duration(milliseconds: 30)),
              );
              await tester.pump();
            }
          })();
          await tester.pump();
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
        String tr(String text) =>
            config.$1 == 'ar' ? arbArabicStrings[text] ?? text : text;
        TimelineStrip strip() =>
            tester.widget<TimelineStrip>(find.byType(TimelineStrip));
        TimelinePanel panel() =>
            tester.widget<TimelinePanel>(find.byType(TimelinePanel));
        Future<void> choose(String mode) async {
          if (config.$2 < 600) {
            await tester.tap(find.byTooltip(tr('Display and playback range')));
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 250));
            final title = mode == 'project'
                ? 'Fit project'
                : mode == 'scene'
                ? 'Fit current scene'
                : 'Fit selection';
            await tester.tap(
              find.ancestor(
                of: find.text(tr(title)).last,
                matching: find.byType(CheckedPopupMenuItem<TimelineFit>),
              ),
            );
          } else {
            await tester.tap(find.byKey(ValueKey('timeline-fit-$mode')));
          }
          await tester.pump();
          await tester.pump();
        }

        Future<void> play() async {
          await tester.tap(find.byKey(const ValueKey('timeline-play')));
          await tester.pump(const Duration(milliseconds: 100));
          await tester.pump(const Duration(milliseconds: 100));
        }

        editor.selectScene(1);
        await settle();
        final source = editor.state.project, encoded = source.encode();
        editor.saved();
        final segment = editor.state.plan!.segments[1];
        await choose('scene');
        expect(find.byTooltip(tr('Pause')), findsNothing);
        expect(find.text(tr('Play scene')), findsOneWidget);
        expect(strip().previewRange!.start, segment.start);
        expect(strip().previewRange!.end, segment.end);
        strip().onSeek!(segment.contentStart + .5);
        await tester.pump();
        await play();
        expect(strip().clock!.value, greaterThan(segment.contentStart + .5));
        expect(strip().clock!.value, lessThan(segment.end));
        final range = strip().previewRange;
        final before = strip();
        await tester.pump(const Duration(milliseconds: 100));
        expect(strip(), same(before));
        strip().view!.zoom(.3);
        strip().view!.pan(0);
        await tester.pump();
        expect(strip().previewRange, same(range));
        expect(panel().playbackFit, TimelineFit.scene);
        expect(strip().view!.state.fit, TimelineFit.manual);
        await tester.tap(find.byTooltip(tr('Timeline Zoom In')));
        await tester.pump();
        expect(panel().playbackFit, TimelineFit.scene);
        await tester.tap(find.text(tr('Show playhead')));
        await tester.pump();
        expect(strip().previewRange, same(range));
        // Same-scene artwork selection cannot silently redirect scene playback.
        editor.select('target');
        await tester.pump();
        expect(find.byTooltip(tr('Pause')), findsOneWidget);
        expect(strip().previewRange, same(range));
        await choose('selection');
        expect(find.byTooltip(tr('Pause')), findsNothing);
        expect(find.text(tr('Preview selection')), findsOneWidget);
        expect(strip().previewRange!.start, segment.contentStart - .5);
        await play();
        await choose('project');
        expect(find.byTooltip(tr('Pause')), findsNothing);
        expect(strip().previewRange!.start, 0);
        expect(strip().previewRange!.end, editor.state.plan!.duration);
        expect(find.text(tr('Play project')), findsOneWidget);
        await tester.tap(
          find.descendant(
            of: find.byType(TimelinePanel),
            matching: find.byType(Checkbox),
          ),
        );
        await tester.pump();
        expect(strip().previewRange!.loop, true);
        strip().onSeek!(editor.state.plan!.duration);
        await tester.pump();
        await play();
        expect(strip().clock!.value, lessThan(1));
        await tester.pump(
          Duration(
            milliseconds: (editor.state.plan!.duration * 1000 + 100).round(),
          ),
        );
        expect(strip().clock!.value, 0);
        expect(find.byTooltip(tr('Pause')), findsOneWidget);
        await choose('scene');
        strip().onSeek!(0);
        await tester.pump();
        await play();
        expect(strip().clock!.value, greaterThanOrEqualTo(segment.start));
        await tester.tap(find.byTooltip(tr('Pause')));
        await tester.pump();
        strip().onSeek!(segment.end);
        await tester.pump();
        await play();
        expect(strip().clock!.value, lessThan(segment.end));
        expect(strip().clock!.value, greaterThanOrEqualTo(segment.start));
        editor.selectScene(0);
        await tester.pump();
        expect(find.byTooltip(tr('Pause')), findsNothing);
        expect(strip().previewRange!.end, editor.state.plan!.segments[0].end);
        // Direct clip preview selects the scene intent and uses the full plan.
        strip().onPreview!(1);
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pump(const Duration(milliseconds: 100));
        expect(panel().playbackFit, TimelineFit.scene);
        expect(strip().clock!.value, greaterThanOrEqualTo(segment.start));
        await choose('selection');
        expect(strip().previewRange, isNull);
        expect(
          tester
              .widget<FilledButton>(
                find.descendant(
                  of: find.byKey(const ValueKey('timeline-play')),
                  matching: find.byType(FilledButton),
                ),
              )
              .onPressed,
          isNull,
        );
        editor.select('target');
        await tester.pump();
        expect(strip().previewRange, isNotNull);
        await play();
        editor.deleteSelection();
        await settle();
        expect(strip().previewRange, isNull);
        expect(find.byTooltip(tr('Pause')), findsNothing);
        editor.undo();
        await settle();
        expect(editor.state.project.encode(), encoded);
        editor.select('target');
        await tester.pump();
        expect(strip().previewRange, isNotNull);
        await choose('scene');
        expect(editor.state.project.encode(), encoded);
        expect(editor.state.project, isNotNull);
        expect(tester.takeException(), isNull);
        if (Platform.environment['MBSKETCH_TIMELINE_REVIEW'] == '1') {
          await tester.runAsync(() async {
            final image =
                await (shot.currentContext!.findRenderObject()
                        as RenderRepaintBoundary)
                    .toImage();
            try {
              final bytes = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              final path = File(
                'artifacts/review/timeline-0.8.109/scope-${config.$1}-${config.$2.toInt()}.png',
              );
              await path.parent.create(recursive: true);
              await path.writeAsBytes(bytes!.buffer.asUint8List());
            } finally {
              image.dispose();
            }
          });
        }
      },
    );
  }
}
