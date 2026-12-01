import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/features/focus/domain/focus_effect.dart';
import 'package:mbsketch/features/segment_preview/domain/preview_range.dart';
import 'package:mbsketch/features/timeline_view/presentation/timeline/timeline_panel.dart';
import 'package:mbsketch/features/timeline_view/presentation/timeline/timeline_view_cubit.dart';
import 'package:mbsketch/features/timeline_view/presentation/timeline/workspace_split.dart';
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
  test(
    'panel height preference reloads and cannot overwrite a newer local drag',
    () async {
      final previous = SharedPreferencesAsyncPlatform.instance;
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      final first = WorkspaceHeightCubit();
      final next = WorkspaceHeightCubit();
      try {
        first.resize(480);
        await first.save();
        final reopened = WorkspaceHeightCubit();
        await Future<void>.delayed(Duration.zero);
        expect(reopened.state, 480);
        await reopened.close();
        next.resize(240);
        await Future<void>.delayed(Duration.zero);
        expect(next.state, 240);
        next.resize(500);
        final a = next.save();
        next.resize(520);
        final b = next.save();
        await Future.wait([a, b]);
        final last = WorkspaceHeightCubit();
        await Future<void>.delayed(Duration.zero);
        expect(last.state, 520);
        await last.close();
      } finally {
        await first.close();
        await next.close();
        SharedPreferencesAsyncPlatform.instance = previous;
      }
    },
  );
  for (final config in [
    ('en', 1360.0),
    ('ar', 800.0),
    ('ar', 600.0),
    ('en', 400.0),
  ]) {
    testWidgets(
      'workspace fit/pan/resize/playhead stays isolated ${config.$1} ${config.$2}',
      (tester) async {
        final previous = SharedPreferencesAsyncPlatform.instance;
        SharedPreferencesAsyncPlatform.instance =
            InMemorySharedPreferencesAsync.empty();
        await tester.binding.setSurfaceSize(Size(config.$2, 760));
        addTearDown(() async {
          await tester.pumpWidget(const SizedBox());
          await tester.binding.setSurfaceSize(null);
          SharedPreferencesAsyncPlatform.instance = previous;
        });
        final art = ArtworkStore();
        final target = Graphic(
          id: 'target',
          name: 'Version Constraints',
          duration: 4,
          delay: 1,
          svg: '<svg width="100" height="100"><path d="M10 10L90 90" stroke="blue"/></svg>',
        );
        final scene = Scene(
          id: 'active',
          name: 'Version Constraints',
          graphics: [target],
          holdDuration: 38,
        );
        final settings = const ProjectSettings(
          showBrand: false,
          transition: Transition.crossfade,
          transitionDuration: 1,
        );
        final focused = scene.copyWith(
          cameras: const FocusEffect(
            id: 'focus',
            targetId: 'target',
            start: 19.8,
            transition: .8,
            hold: 2.2,
          ).compile(scene, settings),
        );
        final project = DoodleProject(
          settings: settings,
          scenes: [
            Scene(id: 'intro', name: 'Introduction', holdDuration: 4),
            focused,
            Scene(id: 'short', name: 'Short scene', holdDuration: .02),
            Scene(id: 'end', name: 'Summary', holdDuration: 60),
          ],
        );
        final original = project.encode();
        final plan = await ProjectPlan.build(project, art);
        final clock = ValueNotifier<double>(22.5);
        final snapshot = GlobalKey();
        var selected = -1, builds = 0, seeks = <double>[];
        final reorders = <(int, int)>[];
        Widget build() => MaterialApp(
          locale: Locale(config.$1),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: ThemeData(
            fontFamily: config.$1 == 'ar' ? 'Tajawal' : 'Inter',
            brightness: config.$1 == 'ar' ? Brightness.dark : Brightness.light,
          ),
          home: Scaffold(
            body: RepaintBoundary(
              key: snapshot,
              child: WorkspaceSplit(
                canvas: const ColoredBox(
                  color: Color(0xffeeeeee),
                  child: Center(child: Text('Canvas')),
                ),
                timeline: TimelinePanel(
                  projectId: project.id,
                  plan: plan,
                  sceneId: 'active',
                  selectionRange: (24.8, 29.4),
                  currentTime: () => clock.value,
                  onAdd: () {},
                  playbackControls: const Row(
                    children: [
                      Icon(Icons.play_arrow),
                      SizedBox(width: 8),
                      Text('22.50 / 110.02 s'),
                    ],
                  ),
                  tracks: (view) {
                    builds++;
                    return TimelineStrip(
                      project: project,
                      plan: plan,
                      renderer: DoodleRenderer(art),
                      zoom: 1,
                      view: view,
                      clock: clock,
                      previewRange: const PreviewRange(24.8, 29.4, loop: true),
                      onSeek: seeks.add,
                      selected: 1,
                      onSelect: (i) => selected = i,
                      onMenu: (_, _) {},
                      onCamera: (_, _) {},
                      onAudio: (_) {},
                      onMusic: () {},
                      onAdd: () {},
                      onReorder: (from, to) => reorders.add((from, to)),
                    );
                  },
                ),
              ),
            ),
          ),
        );
        await tester.pumpWidget(build());
        await tester.pumpAndSettle();
        TimelineViewCubit view() =>
            tester.widget<TimelineStrip>(find.byType(TimelineStrip)).view!;
        expect(view().state.fit, TimelineFit.project);
        final oldBuilds = builds;
        for (var i = 0; i < 12; i++) {
          clock.value += .02;
          await tester.pump();
        }
        expect(
          builds,
          oldBuilds,
          reason: 'clock repaints only the playhead, not track widgets',
        );
        view().fit(TimelineFit.selection, 24.8, 29.4);
        await tester.pumpAndSettle();
        expect(view().state.start, closeTo(24.34, 1e-9));
        final fitState = view().state;
        final divider = find.byKey(const ValueKey('timeline-divider'));
        await tester.drag(divider, const Offset(0, -90));
        await tester.pumpAndSettle();
        expect(view().state, same(fitState));
        await tester.tap(divider);
        await tester.pump();
        final beforeKey = tester.getTopLeft(divider).dy;
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
        await tester.pumpAndSettle();
        expect(tester.getTopLeft(divider).dy, lessThan(beforeKey));
        expect(view().state, same(fitState));
        final label = find.text(
          config.$1 == 'ar' ? 'التعليق الصوتي' : 'Voiceover',
        );
        final labelX = tester.getTopLeft(label).dx;
        view().pan(18);
        await tester.pumpAndSettle();
        expect(view().state.fit, TimelineFit.manual);
        expect(tester.getTopLeft(label).dx, labelX);
        final beforeResize = view().state;
        await tester.binding.setSurfaceSize(Size(config.$2 + 60, 760));
        await tester.pumpAndSettle();
        expect(view().state, same(beforeResize));
        view().fit(TimelineFit.project, 0, plan.duration);
        await tester.pumpAndSettle();
        final card = find.byKey(const ValueKey('timeline-scene-active'));
        await tester.tapAt(tester.getCenter(card));
        await tester.pump(const Duration(milliseconds: 400));
        expect(
          selected,
          1,
          reason: 'range shading must not consume clip selection',
        );
        view().fit(TimelineFit.scene, 5, 48);
        await tester.pumpAndSettle();
        final contentScroll = tester
            .widgetList<SingleChildScrollView>(
              find.byType(SingleChildScrollView),
            )
            .singleWhere((w) => w.scrollDirection == Axis.horizontal);
        expect(
          contentScroll.controller!.offset,
          closeTo(
            view().state.start * (config.$2 + 60 - 120) / view().state.span,
            .1,
          ),
        );
        final custom = find.byWidgetPredicate(
          (w) =>
              w is CustomPaint && w.painter.runtimeType.toString() == '_Ruler',
        );
        await tester.tapAt(
          tester.getTopLeft(custom) +
              Offset(contentScroll.controller!.offset + 60, 10),
        );
        await tester.pump();
        expect(seeks, isNotEmpty);
        // The real scene grip still reorders at fitted scale and nonzero offset.
        final grip = find.byKey(const ValueKey('scene-drag-active'));
        final drag = await tester.startGesture(tester.getCenter(grip));
        await drag.moveBy(const Offset(20, 0));
        await tester.pump();
        final y = tester.getCenter(card).dy;
        await drag.moveTo(Offset(124, y));
        await tester.pump();
        await drag.up();
        await tester.pumpAndSettle();
        expect(reorders, [(1, 0)]);
        final cancelled = await tester.startGesture(tester.getCenter(grip));
        await cancelled.moveBy(const Offset(20, 0));
        await tester.pump();
        await tester.binding.setSurfaceSize(Size(config.$2 + 100, 760));
        await tester.pump();
        await cancelled.up();
        await tester.pumpAndSettle();
        expect(
          reorders,
          [(1, 0)],
          reason: 'a viewport resize invalidates drag geometry instead of committing a wrong slot',
        );
        // Short scenes remain selectable from the fixed scene menu at project fit.
        view().fit(TimelineFit.project, 0, plan.duration);
        await tester.pumpAndSettle();
        await tester.tap(find.byType(PopupMenuButton<int>));
        await tester.pumpAndSettle();
        await tester.tap(
          find.ancestor(
            of: find.text('Short scene').last,
            matching: find.byType(CheckedPopupMenuItem<int>),
          ),
        );
        await tester.pumpAndSettle();
        expect(selected, 2);
        view().fit(TimelineFit.scene, 5, 48);
        await tester.pumpAndSettle();
        expect(project.encode(), original);
        expect(tester.takeException(), isNull);
        if (Platform.environment['MBSKETCH_TIMELINE_REVIEW'] == '1') {
          await tester.runAsync(() async {
            final image =
                await (snapshot.currentContext!.findRenderObject()
                        as RenderRepaintBoundary)
                    .toImage();
            try {
              final bytes = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              final file = File(
                'artifacts/review/timeline-0.8.108/${config.$1}-${config.$2.toInt()}.png',
              );
              await file.parent.create(recursive: true);
              await file.writeAsBytes(bytes!.buffer.asUint8List());
            } finally {
              image.dispose();
            }
          });
        }
        await tester.pumpWidget(const SizedBox());
        clock.dispose();
        await art.dispose();
      },
    );
  }
}
