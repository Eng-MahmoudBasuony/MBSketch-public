import 'dart:ui' as ui;
import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/audio_timeline.dart';
import 'package:mbsketch/core/rendering/export_timeline.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/rendering/timeline_layout.dart';
import 'package:mbsketch/features/timeline_view/presentation/timeline/widgets/timeline_strip.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    for (final font in [
      ('Inter', 'assets/fonts/Inter-Regular.ttf'),
      ('Tajawal', 'assets/fonts/Tajawal-Regular.ttf'),
      ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
    ]) {
      await (FontLoader(font.$1)..addFont(rootBundle.load(font.$2))).load();
    }
  });

  test('reorder is atomic, undoable and preserves scene identity, assets and audio', () async {
    final art = ArtworkStore();
    final a = Scene(
      id: 'a',
      name: 'المشهد الأول',
      holdDuration: 2,
      voiceover: const AudioClip(name: 'a.wav', data: 'audio-a'),
      cameras: [CameraMove(end: 1)],
      graphics: [
        Graphic(
          id: 'g',
          duration: 1,
          svg: '<svg width="100" height="100"><path d="M10 10L90 90" stroke="red"/></svg>',
        ),
      ],
    );
    final b = Scene(id: 'b', name: 'Second', holdDuration: 3);
    final project = DoodleProject(
      scenes: [a, b],
      music: const AudioClip(name: 'music.wav', data: 'music'),
      settings: const ProjectSettings(
        transition: Transition.none,
        showBrand: false,
      ),
    );
    final editor = EditorCubit(art, project: project);
    addTearDown(() async {
      await editor.close();
      await art.dispose();
    });
    await editor.rebuild();
    editor.saved();
    editor.select('g');
    final revisions = <EditorState>[];
    final sub = editor.stream.listen(revisions.add);
    editor.reorderScene(0, 1);
    await editor.rebuild();
    expect(editor.state.project.id, project.id);
    expect(editor.state.project.scenes, [b, a]);
    expect(editor.state.scene.id, 'a');
    expect(editor.state.selection, isEmpty);
    expect(editor.state.project.music, same(project.music));
    expect(editor.state.project.settings, same(project.settings));
    expect(editor.dirty, isTrue);
    expect(
      revisions
          .where((s) => s.project.scenes.first.id == 'b')
          .every((s) => s.scene.id == 'a'),
      isTrue,
    );
    final regions = resolveAudioRegions(editor.state.plan!);
    final voice = regions.singleWhere((r) => r.clip.name == 'a.wav');
    expect(voice.start, editor.state.plan!.segments[1].contentStart);
    expect(voice.duration, editor.state.plan!.segments[1].plan.duration);
    final saved = DoodleProject.decode(editor.state.project.encode());
    expect(saved.scenes.map((s) => s.id), ['b', 'a']);
    expect(saved.scenes[1].graphics.single.svg, a.graphics.single.svg);
    expect(saved.scenes[1].voiceover!.toJson(), a.voiceover!.toJson());
    expect(saved.scenes[1].holdDuration, a.holdDuration);
    expect(saved.scenes[1].cameras.single.toJson(), a.cameras.single.toJson());
    editor.undo();
    await editor.rebuild();
    expect(editor.state.project.encode(), project.encode());
    expect(editor.state.scene.id, 'a');
    expect(editor.dirty, isFalse);
    editor.redo();
    await editor.rebuild();
    expect(editor.state.project.scenes, [b, a]);
    expect(editor.state.scene.id, 'a');
    await sub.cancel();
  });

  test(
    'invalid and same-slot reorder do not dirty a project or create history',
    () async {
      final art = ArtworkStore();
      final editor = EditorCubit(art);
      editor.saved();
      editor.reorderScene(-1, 0);
      editor.reorderScene(20, 0);
      editor.reorderScene(0, 0);
      expect(editor.dirty, isFalse);
      expect(editor.canUndo, isFalse);
      await editor.close();
      await art.dispose();
    },
  );

  test(
    'reordered intermediate and final frames match original scene and export',
    () async {
      final art = ArtworkStore();
      final scene = Scene(
        id: 'ink',
        holdDuration: 1,
        graphics: [
          Graphic(
            duration: 2,
            svg: '<svg width="100" height="100"><rect x="10" y="10" width="80" height="80" fill="white" stroke="blue"/><path d="M20 30L75 70" stroke="red" stroke-width="4"/></svg>',
          ),
        ],
      );
      final project = DoodleProject(
        settings: const ProjectSettings(
          transition: Transition.none,
          showBrand: false,
          hand: 4,
        ),
        scenes: [
          scene,
          Scene(id: 'blank', holdDuration: 2),
        ],
      );
      final original = await ProjectPlan.build(project, art);
      final reordered = await ProjectPlan.build(
        project.copyWith(scenes: project.scenes.reversed.toList()),
        art,
      );
      final renderer = DoodleRenderer(art);
      for (final t in [.5, 1.5, 2.5]) {
        final before = await renderer.frame(original, t);
        final global = reordered.segments[1].contentStart + t;
        final after = await renderer.frame(reordered, global);
        final exported = await renderer.frame(
          reordered,
          global,
          exportSample: ExportSample(global, sceneIndex: 1, sceneTime: t),
        );
        Future<List<int>> bytes(ui.Image image) async =>
            (await image.toByteData())!.buffer.asUint8List();
        expect(await bytes(after), await bytes(before));
        expect(await bytes(exported), await bytes(after));
        before.dispose();
        after.dispose();
        exported.dispose();
      }
      await art.dispose();
    },
  );

  test(
    'insertion slots include both ends and respect variable card widths',
    () {
      final layout = TimelineLayout(
        DoodleProject(
          scenes: [
            Scene(),
            Scene(cameras: [CameraMove(end: 20)]),
            Scene(),
          ],
        ),
        1,
      );
      expect(layout.insertionAt(-20), 0);
      expect(layout.insertionAt(layout.cards[1].x + 10), 1);
      expect(
        layout.insertionAt(layout.cards[1].x + layout.cards[1].width - 10),
        2,
      );
      expect(layout.insertionAt(layout.width), 3);
      expect(layout.insertionX(0), 0);
      expect(layout.insertionX(3), layout.realWidth);
    },
  );

  for (final language in ['en', 'ar']) {
    testWidgets('edge scrolling and stale drag cancellation $language', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(600, 300));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final art = ArtworkStore();
      var project = DoodleProject(
        scenes: List.generate(10, (i) => Scene(id: '$i', name: 'Scene $i')),
      );
      late StateSetter update;
      var drops = 0;
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(language),
          supportedLocales: const [Locale('en'), Locale('ar')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                update = setState;
                return SizedBox(
                  height: 180,
                  child: TimelineStrip(
                    project: project,
                    plan: null,
                    renderer: DoodleRenderer(art),
                    zoom: 1,
                    selected: 0,
                    onSelect: (_) {},
                    onMenu: (_, _) {},
                    onCamera: (_, _) {},
                    onAudio: (_) {},
                    onMusic: () {},
                    onAdd: () {},
                    onReorder: (_, _) {
                      drops++;
                    },
                  ),
                );
              },
            ),
          ),
        ),
      );
      final ar = language == 'ar';
      final grip = find.byKey(ValueKey('scene-drag-${ar ? 9 : 0}'));
      final gesture = await tester.startGesture(tester.getCenter(grip));
      await gesture.moveBy(Offset(ar ? -20 : 20, 0));
      await tester.pump();
      await gesture.moveTo(Offset(ar ? 8 : 592, 110));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 100));
      final scrollable = tester.state<ScrollableState>(
        find.byType(Scrollable).first,
      );
      expect(scrollable.position.pixels, greaterThan(100));
      // A changed scene list invalidates the drag rather than moving the wrong index.
      update(
        () => project = project.copyWith(
          scenes: project.scenes.reversed.toList(),
        ),
      );
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
      expect(drops, 0);
      expect(find.byKey(const ValueKey('scene-drop-indicator')), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await art.dispose();
    });
  }

  for (final language in ['en', 'ar']) {
    for (final zoom in [.25, 1.0]) {
      testWidgets(
        'direct scene grip drag preserves taps and cancels safely $language zoom $zoom',
        (tester) async {
          await tester.binding.setSurfaceSize(const Size(800, 300));
          addTearDown(() => tester.binding.setSurfaceSize(null));
          final art = ArtworkStore();
          var project = DoodleProject(
            scenes: [
              Scene(id: 'a', name: 'A'),
              Scene(id: 'b', name: 'B'),
              Scene(id: 'c', name: 'C'),
            ],
          );
          var selected = -1, drops = 0;
          final evidence = GlobalKey();
          await tester.pumpWidget(
            RepaintBoundary(
              key: evidence,
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: ThemeData(
                  fontFamily: 'Inter',
                  fontFamilyFallback: const ['Tajawal'],
                  brightness: language == 'ar'
                      ? Brightness.dark
                      : Brightness.light,
                ),
                locale: Locale(language),
                supportedLocales: const [Locale('en'), Locale('ar')],
                localizationsDelegates: GlobalMaterialLocalizations.delegates,
                home: Scaffold(
                  body: StatefulBuilder(
                    builder: (context, update) => SizedBox(
                      height: 180,
                      child: TimelineStrip(
                        project: project,
                        plan: null,
                        renderer: DoodleRenderer(art),
                        zoom: zoom,
                        selected: 0,
                        onSelect: (i) => selected = i,
                        onMenu: (_, _) {},
                        onCamera: (_, _) {},
                        onAudio: (_) {},
                        onMusic: () {},
                        onAdd: () {},
                        onReorder: (from, to) => update(() {
                          drops++;
                          final scenes = [...project.scenes];
                          scenes.insert(to, scenes.removeAt(from));
                          project = project.copyWith(scenes: scenes);
                        }),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          final gripA = find.byKey(const ValueKey('scene-drag-a'));
          await tester.tap(gripA);
          await tester.pump(const Duration(milliseconds: 350));
          expect(selected, 0);
          final target = tester.getRect(
            find.byKey(const ValueKey('timeline-scene-c')),
          );
          final gesture = await tester.startGesture(tester.getCenter(gripA));
          await gesture.moveBy(const Offset(20, 0));
          await tester.pump();
          await gesture.moveTo(Offset(target.right - 5, target.center.dy));
          await tester.pump(const Duration(milliseconds: 20));
          expect(
            find.byKey(const ValueKey('scene-drop-indicator')),
            findsOneWidget,
          );
          if (Platform.environment['TIMELINE_EVIDENCE'] == '1') {
            await tester.runAsync(() async {
              final image =
                  await (evidence.currentContext!.findRenderObject()
                          as RenderRepaintBoundary)
                      .toImage(pixelRatio: 2);
              final data = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              await File('/tmp/timeline-drag-$language-$zoom.png')
                  .writeAsBytes(data!.buffer.asUint8List());
              image.dispose();
            });
          }
          await gesture.up();
          await tester.pumpAndSettle();
          expect(drops, 1);
          expect(project.scenes.map((s) => s.id), ['b', 'c', 'a']);
          final cancel = await tester.startGesture(
            tester.getCenter(find.byKey(const ValueKey('scene-drag-b'))),
          );
          await cancel.moveBy(const Offset(20, 0));
          await tester.pump();
          await cancel.moveTo(const Offset(400, 260));
          await tester.pump();
          await cancel.up();
          await tester.pumpAndSettle();
          expect(drops, 1);
          final first = tester.getRect(
            find.byKey(const ValueKey('timeline-scene-b')),
          );
          final reverse = await tester.startGesture(
            tester.getCenter(find.byKey(const ValueKey('timeline-scene-a'))),
          );
          await tester.pump(const Duration(milliseconds: 600));
          await reverse.moveTo(Offset(first.left + 4, first.center.dy));
          await tester.pump();
          await reverse.up();
          await tester.pumpAndSettle();
          expect(drops, 2);
          expect(project.scenes.map((s) => s.id), ['a', 'b', 'c']);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
          await art.dispose();
        },
      );
    }
  }
}
