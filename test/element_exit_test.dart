import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/element_exit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/element_exit_plan.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/features/segment_preview/domain/preview_range.dart';

Graphic square(String id) => Graphic(
  id: id,
  x: 10,
  y: 10,
  width: 40,
  height: 40,
  svg: '<svg xmlns="http://www.w3.org/2000/svg" width="40" height="40"><path d="M0 0H40V40H0Z" fill="#000000"/></svg>',
  duration: 1,
  sourceJson: freezeSource({
    'custom': {'keep': true},
  }),
);
const settings = ProjectSettings(
  videoWidth: 100,
  videoHeight: 100,
  hand: 4,
  transition: Transition.none,
);
Future<int> pixel(
  DoodleRenderer renderer,
  ScenePlan plan,
  double time, {
  bool editing = false,
  bool cached = true,
}) async {
  final recorder = ui.PictureRecorder();
  renderer.paintScene(
    ui.Canvas(recorder),
    settings,
    plan,
    time,
    editing: editing,
    showHand: false,
    usePreviewCache: cached,
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(100, 100);
  final data = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
  final result = data.getUint8((30 * 100 + 30) * 4);
  image.dispose();
  picture.dispose();
  return result;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('legacy, invalid and future configurations stay visible; saved settings round trip', () {
    final old = square('a');
    expect(ElementExitSettings.of(old), isNull);
    expect(ElementExitSettings.apply(old, null), same(old));
    const exit = ElementExitSettings(
      hold: 2,
      duration: .5,
      motion: ExitMotion.slide,
      direction: ExitDirection.up,
    );
    final updated = ElementExitSettings.apply(old, exit);
    final restored = Graphic.fromJson(jsonDecode(jsonEncode(updated.toJson())));
    expect(ElementExitSettings.of(restored), exit);
    expect(restored.id, old.id);
    expect(restored.svg, old.svg);
    expect(restored.duration, old.duration);
    expect(restored.sourceJson['custom'], old.sourceJson['custom']);
    expect(ElementExitSettings.apply(updated, exit), same(updated));
    expect(
      ElementExitSettings.of(ElementExitSettings.apply(updated, null)),
      isNull,
    );
    for (final hold in [-1.0, double.nan, double.infinity, 3601.0]) {
      expect(
        ElementExitSettings.apply(old, ElementExitSettings(hold: hold)),
        same(old),
      );
    }
    final unknown = old.copyWith(
      sourceJson: {
        elementExitKey: {...exit.toJson(), 'motion': 'future'},
      },
    );
    expect(ElementExitSettings.of(unknown), isNull);
    expect(
      unknown.toJson()[elementExitKey],
      unknown.sourceJson[elementExitKey],
    );
  });
  test('all strategies share endpoints and handle instantaneous exit and backward seeking', () {
    for (final motion in ExitMotion.values) {
      final plan = ElementExitPlan(
        ElementExitSettings(hold: 2, duration: .5, motion: motion),
        1,
      );
      expect(plan.start, 3);
      expect(plan.end, 3.5);
      expect(plan.progress(2.9), 0);
      expect(plan.progress(3), 0);
      expect(
        plan.strategy.opacity(plan.easedProgress(3.25)),
        closeTo(.5, 1e-9),
      );
      expect(plan.progress(3.5), 1);
      expect(plan.progress(99), 1);
      expect(plan.progress(2), 0);
    }
    final instant = ElementExitPlan(
      const ElementExitSettings(hold: 0, duration: 0),
      0,
    );
    expect(instant.progress(-.01), 0);
    expect(instant.progress(0), 1);
  });
  test('exit is prepared once; scene/audio/camera clocks and following draw starts are preserved', () async {
    final store = ArtworkStore();
    addTearDown(store.dispose);
    final original = Scene(
      graphics: [square('a'), square('b')],
      holdDuration: 10,
    );
    final before = await ScenePlan.build(original, settings, store);
    final modified = original.copyWith(
      graphics: [
        ElementExitSettings.apply(
          original.graphics[0],
          const ElementExitSettings(),
        ),
        original.graphics[1],
      ],
    );
    final after = await ScenePlan.build(
      modified,
      settings,
      store,
      previous: before,
    );
    expect(after.duration, before.duration);
    expect(after.graphics[1].start, before.graphics[1].start);
    expect(after.graphics[0].artwork, same(before.graphics[0].artwork));
    expect(after.graphics[0].exit!.start, 4);
    final project = await ProjectPlan.build(
      DoodleProject(settings: settings, scenes: [modified]),
      store,
    );
    final range = PreviewRange.selected(project, 0, {'a'}, before: 0, after: 0);
    expect(range.end - project.segments[0].contentStart, closeTo(4.35, 1e-9));
    final shortProject = await ProjectPlan.build(
      DoodleProject(
        settings: settings,
        scenes: [modified.copyWith(holdDuration: 0), Scene(holdDuration: 10)],
      ),
      store,
    );
    expect(
      PreviewRange.selected(shortProject, 0, {'a'}, before: 0, after: 0).end,
      shortProject.segments[0].contentStart +
          shortProject.segments[0].plan.duration,
    );
  });
  test('shared renderer preserves legacy and editor artwork; all exits fade intermediate frames then vanish', () async {
    final store = ArtworkStore();
    addTearDown(store.dispose);
    final renderer = DoodleRenderer(store);
    final legacy = await ScenePlan.build(
      Scene(graphics: [square('legacy')], holdDuration: 8),
      settings,
      store,
    );
    expect(await pixel(renderer, legacy, 6), 0);
    for (final motion in ExitMotion.values) {
      final graphic = ElementExitSettings.apply(
        square('a'),
        ElementExitSettings(hold: 1, duration: 1, motion: motion),
      );
      final plan = await ScenePlan.build(
        Scene(graphics: [graphic], holdDuration: 8),
        settings,
        store,
      );
      expect(await pixel(renderer, plan, 1.5), 0);
      expect(await pixel(renderer, plan, 2.5), inInclusiveRange(120, 135));
      expect(await pixel(renderer, plan, 3), 255);
      expect(await pixel(renderer, plan, 1.5), 0);
      expect(await pixel(renderer, plan, 4, editing: true), 0);
      expect(
        await pixel(renderer, plan, 2.5, cached: false),
        await pixel(renderer, plan, 2.5),
      );
    }
  });
  test('exit reveals overlapping legacy artwork without changing compositing, rotation or transparent alpha', () async {
    final store = ArtworkStore();
    addTearDown(store.dispose);
    final renderer = DoodleRenderer(store);
    final bottom = square('bottom').copyWith(
      duration: 0,
      svg: square('bottom').svg!.replaceAll('#000000', '#ff0000'),
    );
    final top = ElementExitSettings.apply(
      square('top').copyWith(duration: 0, rotation: .2),
      const ElementExitSettings(hold: 1, duration: 1),
    );
    for (final background in [
      BoardBackground.board,
      BoardBackground.transparent,
    ]) {
      final config = settings.copyWith(boardBackground: background);
      final plan = await ScenePlan.build(
        Scene(graphics: [bottom, top], holdDuration: 5),
        config,
        store,
      );
      Future<List<int>> rgba(double time, {bool completed = false}) async {
        final recorder = ui.PictureRecorder();
        renderer.paintScene(
          ui.Canvas(recorder),
          config,
          plan,
          time,
          showHand: false,
          completedArtwork: completed,
        );
        final picture = recorder.endRecording();
        final image = await picture.toImage(100, 100);
        final bytes = (await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!.buffer.asUint8List();
        final result = bytes.sublist(
          (30 * 100 + 30) * 4,
          (30 * 100 + 30) * 4 + 4,
        );
        image.dispose();
        picture.dispose();
        return result;
      }

      expect(await rgba(.5), [0, 0, 0, 255]);
      expect((await rgba(1.5)).first, inInclusiveRange(120, 135));
      expect(await rgba(2), [255, 0, 0, 255]);
      expect(await rgba(.5), [0, 0, 0, 255]);
      expect(await rgba(3, completed: true), [0, 0, 0, 255]);
    }
  });
  test('batch commit changes unlocked targets only, preserves data, is one undo and no-op has no history', () async {
    final store = ArtworkStore();
    addTearDown(store.dispose);
    final a = square('a'),
        b = square('b').copyWith(locked: true),
        c = square('c');
    final editor = EditorCubit(
      store,
      project: DoodleProject(
        settings: settings,
        scenes: [
          Scene(graphics: [a, b, c], holdDuration: 10),
        ],
      ),
    );
    addTearDown(editor.close);
    final original = editor.state.project;
    editor.setElementExit({'a', 'b'}, const ElementExitSettings());
    expect(ElementExitSettings.of(editor.state.scene.graphics[0]), isNotNull);
    expect(editor.state.scene.graphics[1], same(b));
    expect(editor.state.scene.graphics[2], same(c));
    final committed = editor.state.project;
    editor.setElementExit({'a'}, const ElementExitSettings());
    expect(editor.state.project, same(committed));
    editor.undo();
    expect(editor.state.project, same(original));
    editor.redo();
    expect(ElementExitSettings.of(editor.state.scene.graphics[0]), isNotNull);
  });
}
