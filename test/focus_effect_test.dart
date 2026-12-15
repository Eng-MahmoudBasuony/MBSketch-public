import 'dart:ui';
import 'dart:io';
import 'dart:convert';

import 'package:flutter/services.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/graphic_transform.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/features/focus/domain/focus_effect.dart';
import 'package:mbsketch/features/focus/presentation/focus_editor/focus_draft_cubit.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/features/drawing/domain/drawing_geometry.dart';
import 'package:mbsketch/features/drawing/domain/drawing_stroke.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('live focus drafts share compiled artwork, leave source intact and clear invalid drafts', () async {
    final target = Graphic(id: 'target', width: 200, height: 100);
    final source = Scene(graphics: [target]);
    final settings = ProjectSettings();
    final sourcePlan = ScenePlan(source, const [], 2);
    final original = source.toJson();
    final cubit = FocusDraftCubit(
      source,
      settings,
      sourcePlan,
      const FocusEffect(id: 'focus', targetId: 'target', start: 2),
    );
    for (var i = 0; i < 60; i++) {
      cubit.update(cubit.state.effect.copyWith(padding: i / 100));
      expect(cubit.state.plan!.graphics, same(sourcePlan.graphics));
      expect(cubit.state.plan!.paintOrder, same(sourcePlan.paintOrder));
      expect(cubit.state.error, isNull);
      expect(source.toJson(), original);
    }
    cubit.update(cubit.state.effect.copyWith(start: -1));
    expect(cubit.state.plan, isNull);
    expect(cubit.state.moves, isEmpty);
    expect(cubit.state.error, isNotNull);
    cubit.update(cubit.state.effect.copyWith(start: 2));
    expect(cubit.state.error, isNull);
    await cubit.close();
  });
  test('padding, independent return and disabled tracks persist without changing legacy timing', () {
    final settings = ProjectSettings();
    final target = Graphic(
      id: 'target',
      x: 200,
      y: 120,
      width: 220,
      height: 100,
    );
    final scene = Scene(graphics: [target]);
    const effect = FocusEffect(
      id: 'focus',
      targetId: 'target',
      start: 2,
      returnDuration: .4,
    );
    final tight = effect.copyWith(padding: 0).compile(scene, settings);
    final loose = effect.copyWith(padding: .8).compile(scene, settings);
    expect(loose.first.toZoom, lessThan(tight.first.toZoom));
    expect(loose.last.end - loose.last.start, closeTo(.4, 1e-9));
    expect(
      effect.copyWith(returnDuration: null).returnTransition,
      effect.transition,
    );
    final focused = scene.copyWith(cameras: loose);
    final shifted = focused.copyWith(
      graphics: [target.copyWith(x: 650, y: 300)],
    );
    final draft = FocusDraftCubit(
      shifted,
      settings,
      null,
      FocusEffect.of(loose.first)!,
    );
    draft.update(draft.state.effect.copyWith(enabled: false));
    expect(draft.state.moves.first.id, loose.first.id);
    expect(draft.state.moves.first.toX, loose.first.toX);
    expect(draft.state.moves.first.toZoom, loose.first.toZoom);
    draft.close();
    final disabled = FocusEffect.setEnabled(focused, effect.id, false);
    expect(disabled.map((c) => c.id), loose.map((c) => c.id));
    final reopened = Scene.fromJson(
      focused.copyWith(cameras: disabled).toJson(),
    );
    expect(FocusEffect.of(reopened.cameras.first)!.enabled, false);
    expect(FocusEffect.of(reopened.cameras.first)!.padding, .8);
    final camera = CameraTimeline(reopened.cameras).resolve(settings.size, 3);
    expect(camera.scale, 1);
    expect(camera.translate, Offset.zero);
    final enabled = FocusEffect.setEnabled(reopened, effect.id, true);
    expect(
      CameraTimeline(enabled).resolve(settings.size, 3).scale,
      loose.first.toZoom,
    );
    final conflicting = reopened.copyWith(
      cameras: [...disabled, CameraMove(start: 2, end: 3)],
    );
    expect(
      () => FocusEffect.setEnabled(conflicting, effect.id, true),
      throwsFormatException,
    );
    final json = {
      ...loose.first.toJson(),
      FocusEffect.key: {
        'version': 1,
        'id': 'legacy',
        'targetId': 'target',
        'start': 2,
        'transition': .8,
        'hold': 1.5,
        'return': true,
      },
    };
    final legacy = FocusEffect.of(CameraMove.fromJson(json))!;
    expect(legacy.padding, .15);
    expect(legacy.returnTransition, .8);
    expect(legacy.enabled, true);
  });
  test('focus captures rotated bounds, uses timeline reference and returns deterministically', () {
    final target = Graphic(
      id: 'target',
      x: 120,
      y: 150,
      width: 160,
      height: 70,
      rotation: .8,
    );
    final prior = CameraMove(start: 0, end: 1, toX: 340, toY: 210, toZoom: 1.4);
    final scene = Scene(graphics: [target], cameras: [prior]);
    const focus = FocusEffect(id: 'focus', targetId: 'target', start: 2);
    for (final settings in [
      ProjectSettings(),
      ProjectSettings(videoWidth: 1080, videoHeight: 1920),
    ]) {
      final moves = focus.compile(scene, settings);
      final timeline = CameraTimeline([prior, ...moves]);
      final reference = CameraTimeline([prior]).resolve(settings.size, 2);
      for (final t in [2.0, 2.4, 2.8, 3.2, 4.3, focus.end, focus.end + 3]) {
        final state = timeline.resolve(settings.size, t);
        final reopened = Scene.fromJson(
          scene.copyWith(cameras: [prior, ...moves]).toJson(),
        );
        final seeked = CameraTimeline(reopened.cameras)
            .resolve(settings.size, t);
        expect(state.scale, seeked.scale);
        expect(state.translate, seeked.translate);
        if (t == 2 || t >= focus.end) {
          expect(state.scale, closeTo(reference.scale, 1e-9));
          expect(
            (state.translate - reference.translate).distance,
            lessThan(1e-8),
          );
        }
      }
      final settled = timeline.resolve(settings.size, 3);
      final transformed = graphicBounds(target);
      expect(
        transformed.topLeft * settled.scale + settled.translate,
        isNotNull,
      );
      for (final p in graphicCorners(target)) {
        final framed = p * settled.scale + settled.translate;
        expect(framed.dx, inInclusiveRange(0, settings.size.width));
        expect(framed.dy, inInclusiveRange(0, settings.size.height));
      }
      expect(FocusEffect.of(moves.first)!.targetIds, [target.id]);
      expect(
        FocusEffect.of(moves.first)!.framing!.bounds,
        graphicBounds(target),
      );
    }
  });
  test('overlaps are rejected, adjacent camera moves remain intact, optional no-return persists', () {
    final target = Graphic(id: 'target', width: 120, height: 70);
    final scene = Scene(
      graphics: [target],
      cameras: [CameraMove(start: 4, end: 5)],
    );
    expect(
      () => const FocusEffect(
        id: 'f',
        targetId: 'target',
        start: 2,
      ).compile(scene, ProjectSettings()),
      throwsFormatException,
    );
    const adjacent = FocusEffect(
      id: 'f',
      targetId: 'target',
      start: 1,
      transition: .5,
      hold: 2,
    );
    expect(adjacent.end, 4);
    expect(adjacent.compile(scene, ProjectSettings()), hasLength(3));
    expect(
      () => const FocusEffect(
        id: 'f',
        targetId: 'target',
        start: 1,
        returnToStart: false,
      ).compile(scene, ProjectSettings()),
      throwsFormatException,
    );
    final plain = Scene(graphics: [target]);
    const held = FocusEffect(
      id: 'f',
      targetId: 'target',
      start: 1,
      returnToStart: false,
    );
    final timeline = CameraTimeline(held.compile(plain, ProjectSettings()));
    expect(
      timeline.resolve(const Size(960, 540), 30).scale,
      timeline.resolve(const Size(960, 540), held.end).scale,
    );
    expect(
      () => held.compile(
        Scene(graphics: [target.copyWith(width: 0)]),
        ProjectSettings(),
      ),
      throwsFormatException,
    );
  });
  test(
    'focus deletion/undo preserve target, legacy cameras and project identity',
    () async {
      final store = ArtworkStore();
      final target = Graphic(
        id: 'target',
        svg: '<svg width="100" height="70"><path d="M0 0L100 70"/></svg>',
        width: 100,
        height: 70,
      );
      final legacy = CameraMove(start: 0, end: 1);
      final scene = Scene(graphics: [target], cameras: [legacy]);
      final editor = EditorCubit(
        store,
        project: DoodleProject(scenes: [scene]),
      );
      final focus = const FocusEffect(
        id: 'f',
        targetId: 'target',
        start: 2,
      ).compile(scene, editor.state.project.settings);
      editor.replaceScene(scene.copyWith(cameras: [legacy, ...focus]));
      editor.select(target.id);
      editor.deleteSelection();
      expect(editor.state.scene.cameras, [legacy, ...focus]);
      editor.undo();
      expect(editor.state.scene.cameras.length, 4);
      expect(editor.state.scene.graphics.single, same(target));
      editor.redo();
      expect(editor.state.scene.cameras, [legacy, ...focus]);
      editor.undo();
      final captured = editor.state.scene.cameras
          .map((c) => c.toJson())
          .toList();
      editor.updateGraphic(
        target.copyWith(x: 400, rotation: .7, delay: 4, duration: 8),
      );
      expect(
        editor.state.scene.cameras.map((c) => c.toJson()).toList(),
        captured,
      );
      final sourceId = editor.state.project.id;
      editor.duplicateScene();
      expect(editor.state.project.id, sourceId);
      expect(editor.state.project.scenes.length, 2);
      final duplicate = editor.state.scene;
      final duplicatedTarget = duplicate.graphics.single;
      expect(duplicatedTarget.id, isNot(target.id));
      expect(duplicate.cameras.first, same(legacy));
      final groups = duplicate.cameras.skip(1).map(FocusEffect.of).toList();
      expect(groups.every((f) => f!.targetId == duplicatedTarget.id), true);
      expect(groups.map((f) => f!.id).toSet().length, 1);
      expect(groups.first!.id, isNot('f'));
      expect(
        duplicate.cameras
            .skip(1)
            .map((c) => c.id)
            .toSet()
            .intersection(focus.map((c) => c.id).toSet()),
        isEmpty,
      );
      expect(
        editor.state.project.scenes.first.cameras
            .map((c) => c.toJson())
            .toList(),
        captured,
      );
      final reopened = DoodleProject.decode(editor.state.project.encode());
      expect(
        FocusEffect.of(reopened.scenes.last.cameras[1])!.targetId,
        duplicatedTarget.id,
      );
      await editor.rebuild();
      await editor.close();
      await store.dispose();
    },
  );
  test('multi-target Arabic English frame arrow render matches export at intermediate times', () async {
    final store = ArtworkStore();
    final dir = Directory('artifacts/review/focus-selection/render');
    await dir.create(recursive: true);
    try {
      final font = base64Encode(
        (await rootBundle.load('assets/fonts/Tajawal-Regular.ttf')).buffer
            .asUint8List(),
      );
      final graphics = [
        Graphic(
          id: 'arabic',
          name: 'العربية',
          text: 'تركيز الكاميرا',
          font: 'Tajawal',
          fontData: font,
          x: 120,
          y: 100,
          width: 260,
          height: 65,
          duration: .4,
        ),
        Graphic(
          id: 'english',
          name: 'English',
          text: 'Focus selection',
          font: 'Tajawal',
          fontData: font,
          x: 850,
          y: 180,
          width: 280,
          height: 65,
          rotation: -.2,
          duration: .4,
          color: 0xff8647c9,
        ),
        Graphic(
          id: 'frame',
          name: 'Frame',
          svg: '<svg width="350" height="180"><rect x="5" y="5" width="340" height="170" fill="white" stroke="black" stroke-width="5"/></svg>',
          x: 80,
          y: 60,
          width: 350,
          height: 180,
          duration: .4,
        ),
        DrawingGeometry.graphic(
          DrawingStroke(
            tool: DrawingTool.curvedArrow,
            style: const DrawingStyle(color: 0xff2562d0, width: 5),
            points: const [Offset(450, 180), Offset(720, 220)],
          ),
          name: 'Arrow',
        ).copyWith(id: 'arrow', duration: .4),
      ];
      final scene = Scene(
        graphics: [graphics[2], graphics[0], graphics[1], graphics[3]],
      );
      final settings = ProjectSettings(
        boardBackground: BoardBackground.transparent,
      );
      final effect = FocusEffect.selection(
        id: 'multi',
        targetIds: graphics.map((g) => g.id).toList(),
        start: 1.6,
        transition: .4,
        hold: .5,
        returnDuration: .4,
      );
      final project = DoodleProject(
        title: 'Focus selection QA',
        settings: settings,
        scenes: [scene.copyWith(cameras: effect.compile(scene, settings))],
      );
      await File('${dir.path}/multi-focus.mbsketch')
          .writeAsString(project.encode());
      final plan = await ProjectPlan.build(project, store);
      final renderer = DoodleRenderer(store);
      for (final time in [0.0, 1.6, 1.8, 2.0, 2.3, 2.5, 2.7, 2.9]) {
        final recorder = PictureRecorder();
        renderer.paintProject(
          Canvas(recorder),
          settings.size,
          plan,
          time,
          hideHand: true,
          usePreviewCache: false,
        );
        final picture = recorder.endRecording();
        final preview = await picture.toImage(
          settings.size.width.round(),
          settings.size.height.round(),
        );
        final export = await renderer.frame(
          plan,
          time,
          hideHand: true,
          scale: 1,
        );
        try {
          expect(
            (await preview.toByteData(format: ImageByteFormat.rawRgba))!.buffer
                .asUint8List(),
            orderedEquals(
              (await export.toByteData(format: ImageByteFormat.rawRgba))!.buffer
                  .asUint8List(),
            ),
          );
          await File('${dir.path}/frame-${time.toStringAsFixed(1)}.png')
              .writeAsBytes(
                (await export.toByteData(format: ImageByteFormat.png))!.buffer
                    .asUint8List(),
              );
        } finally {
          preview.dispose();
          export.dispose();
          picture.dispose();
        }
      }
    } finally {
      await store.dispose();
    }
  });
  test('focus playback and exported intermediate frames match on transparent artwork', () async {
    final store = ArtworkStore();
    try {
      final graphic = DrawingGeometry.graphic(
        DrawingStroke(
          tool: DrawingTool.curvedArrow,
          style: const DrawingStyle(color: 0xff8647c9, width: 6),
          points: const [Offset(150, 100), Offset(360, 210)],
        ),
        name: 'Arrow',
      ).copyWith(rotation: .2, duration: 2);
      final scene = Scene(graphics: [graphic]);
      final settings = ProjectSettings(
        boardBackground: BoardBackground.transparent,
      );
      const focusStart = .3;
      final focus = FocusEffect(
        id: 'f',
        targetId: graphic.id,
        start: focusStart,
      );
      final plan = await ProjectPlan.build(
        DoodleProject(
          settings: settings,
          scenes: [scene.copyWith(cameras: focus.compile(scene, settings))],
        ),
        store,
      );
      final renderer = DoodleRenderer(store);
      for (final time in [0.0, .3, .7, 1.1, 2.6, 3.0, focus.end]) {
        final recorder = PictureRecorder();
        renderer.paintProject(
          Canvas(recorder),
          settings.size,
          plan,
          time,
          hideHand: true,
          usePreviewCache: false,
        );
        final picture = recorder.endRecording();
        final preview = await picture.toImage(
          settings.size.width.round(),
          settings.size.height.round(),
        );
        final exported = await renderer.frame(
          plan,
          time,
          hideHand: true,
          scale: 1,
        );
        try {
          expect(
            (await preview.toByteData(format: ImageByteFormat.rawRgba))!.buffer
                .asUint8List(),
            orderedEquals(
              (await exported.toByteData(format: ImageByteFormat.rawRgba))!
                  .buffer
                  .asUint8List(),
            ),
          );
        } finally {
          preview.dispose();
          exported.dispose();
          picture.dispose();
        }
      }
    } finally {
      await store.dispose();
    }
  });
}
