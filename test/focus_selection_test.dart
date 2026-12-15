import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/graphic_transform.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/features/focus/presentation/focus_editor/focus_draft_cubit.dart';
import 'package:mbsketch/features/focus/domain/focus_effect.dart';
import 'package:mbsketch/features/focus/domain/focus_targets.dart';
import 'package:mbsketch/features/timeline_view/domain/sessions/playback_scope_cubit.dart';

const svg = '<svg width="100" height="60"><path d="M0 0L100 60"/></svg>';
Graphic graphic(
  String id, {
  double x = 0,
  bool visible = true,
  bool locked = false,
  String? group,
}) => Graphic(
  id: id,
  svg: svg,
  x: x,
  width: 100,
  height: 60,
  visible: visible,
  locked: locked,
  groupId: group,
);

void main() {
  test('target resolver consumes a lazy input only once, without a retained helper cache', () {
    var enumerations = 0;
    Iterable<String> ids() sync* {
      enumerations++;
      yield 'a';
      yield 'b';
    }

    final targets = FocusTargets(
      Scene(graphics: [graphic('a'), graphic('b'), graphic('other')]),
      ids(),
    );
    expect(enumerations, 1);
    expect(targets.ids, ['a', 'b']);
    expect(targets.visible.map((g) => g.id), ['a', 'b']);
  });
  test(
    'selection expands visible group members including locked, not hidden',
    () {
      final scene = Scene(
        graphics: [
          graphic('a', group: 'g'),
          graphic('b', group: 'g', locked: true),
          graphic('hidden', group: 'g', visible: false),
          graphic('c'),
        ],
      );
      final targets = FocusTargets.selection(scene, {'a', 'c'});
      expect(targets.ids, ['a', 'b', 'c']);
      expect(() => targets.ids.add('new'), throwsUnsupportedError);
      expect(FocusTargets(scene, ['a', 'hidden', 'missing']).missingCount, 1);
      expect(FocusTargets(scene, ['a', 'hidden']).hiddenCount, 1);
    },
  );

  test(
    'union frames rotated overlapping and distant members with zoom out',
    () {
      final scene = Scene(
        graphics: [
          graphic('a').copyWith(rotation: .8),
          graphic('overlap', x: 20),
          graphic('distant', x: 2600),
        ],
      );
      for (final settings in [
        ProjectSettings(),
        ProjectSettings(videoWidth: 1080, videoHeight: 1920),
      ]) {
        final effect = FocusEffect.selection(
          id: 'f',
          targetIds: ['a', 'overlap', 'distant'],
          start: 1,
        );
        final moves = effect.compile(scene, settings);
        final camera = CameraTimeline(moves).resolve(settings.size, 2);
        expect(camera.scale, lessThan(1));
        for (final g in scene.graphics) {
          for (final p in graphicCorners(g)) {
            final q = p * camera.scale + camera.translate;
            expect(q.dx, inInclusiveRange(0, settings.size.width));
            expect(q.dy, inInclusiveRange(0, settings.size.height));
          }
        }
        expect(FocusEffect.of(moves.first)!.targetIds, effect.targetIds);
      }
      expect(
        () =>
            FocusEffect.selection(
              id: 'huge',
              targetIds: ['a', 'far'],
              start: 0,
            ).compile(
              Scene(graphics: [graphic('a'), graphic('far', x: 1e9)]),
              ProjectSettings(),
            ),
        throwsFormatException,
      );
    },
  );

  test('default start uses current compiled schedule and rejects same IDs stale plan', () async {
    final store = ArtworkStore();
    try {
      final scene = Scene(
        graphics: [
          graphic('a').copyWith(delay: 2, duration: 3),
          graphic('b').copyWith(delay: 4, duration: 5),
        ],
      );
      final plan = await ScenePlan.build(scene, ProjectSettings(), store);
      final targets = FocusTargets(scene, ['a', 'b']);
      expect(
        targets.defaultStart(plan),
        plan.graphics.last.start + plan.graphics.last.duration,
      );
      final changed = scene.copyWith(
        graphics: [
          scene.graphics.first.copyWith(duration: 30),
          scene.graphics.last,
        ],
      );
      expect(
        () => FocusTargets(changed, ['a', 'b']).defaultStart(plan),
        throwsFormatException,
      );
      expect(() => targets.defaultStart(null), throwsFormatException);
    } finally {
      await store.dispose();
    }
  });

  test('saved frame stays fixed through edits and missing targets, refresh is explicit', () async {
    final settings = ProjectSettings();
    final source = Scene(graphics: [graphic('a'), graphic('b', x: 600)]);
    final moves = FocusEffect.selection(
      id: 'f',
      targetIds: ['a', 'b'],
      start: 2,
    ).compile(source, settings);
    final changed = source.copyWith(
      graphics: [graphic('a', x: 900).copyWith(width: 300, delay: 9)],
      cameras: moves,
    );
    final saved = FocusEffect.of(moves.first)!;
    final draft = FocusDraftCubit(changed, settings, null, saved);
    draft.update(draft.state.effect.copyWith(start: 3));
    expect(draft.state.moves.first.toX, moves.first.toX);
    expect(draft.state.moves.first.toZoom, moves.first.toZoom);
    expect(FocusTargets(changed, saved.targetIds).missingCount, 1);
    draft.update(draft.state.effect.copyWith(padding: .4));
    final padded = saved.copyWith(padding: .4).compile(source, settings);
    expect(draft.state.moves.first.toZoom, padded.first.toZoom);
    expect(draft.state.moves.first.toX, moves.first.toX);
    draft.refreshFraming();
    expect(draft.state.moves.first.toX, isNot(moves.first.toX));
    expect(draft.state.effect.targetIds, ['a', 'b']);
    await draft.close();
    final absent = changed.copyWith(graphics: []);
    final missing = FocusDraftCubit(absent, settings, null, saved);
    final before = missing.state.moves;
    missing.refreshFraming();
    expect(missing.state.moves, same(before));
    expect(missing.state.error, isNotNull);
    expect(missing.state.effect.framing!.center, saved.framing!.center);
    await missing.close();
  });

  test('ungroup deletion clipboard duplicate history and reopen preserve snapshots', () async {
    final store = ArtworkStore();
    final source = Scene(
      graphics: [
        graphic('a', group: 'g'),
        graphic('b', x: 600, group: 'g'),
      ],
    );
    final settings = ProjectSettings();
    final moves = FocusEffect.selection(
      id: 'f',
      targetIds: ['a', 'b'],
      start: 2,
    ).compile(source, settings);
    final editor = EditorCubit(
      store,
      project: DoodleProject(
        settings: settings,
        scenes: [source.copyWith(cameras: moves)],
      ),
    );
    final snapshot = moves.map((m) => m.toJson()).toList();
    try {
      editor.select('a');
      editor.ungroup();
      expect(
        editor.state.scene.cameras.map((m) => m.toJson()).toList(),
        snapshot,
      );
      editor.copy();
      editor.paste();
      expect(FocusEffect.of(editor.state.scene.cameras.first)!.targetIds, [
        'a',
        'b',
      ]);
      expect(editor.state.selection.intersection({'a', 'b'}), isEmpty);
      editor.select('a');
      editor.select('b', additive: true);
      editor.deleteSelection();
      expect(
        editor.state.scene.cameras.map((m) => m.toJson()).toList(),
        snapshot,
      );
      expect(FocusTargets(editor.state.scene, ['a', 'b']).missingCount, 2);
      editor.undo();
      editor.redo();
      expect(
        editor.state.scene.cameras.map((m) => m.toJson()).toList(),
        snapshot,
      );
      editor.undo();
      editor.duplicateScene();
      final duplicate = editor.state.scene;
      final effect = FocusEffect.of(duplicate.cameras.first)!;
      expect(effect.targetIds.toSet().intersection({'a', 'b'}), isEmpty);
      expect(
        effect.targetIds.every(
          (id) => duplicate.graphics.any((g) => g.id == id),
        ),
        true,
      );
      expect(
        effect.framing!.toJson(),
        FocusEffect.of(moves.first)!.framing!.toJson(),
      );
      final reopened = DoodleProject.decode(editor.state.project.encode());
      expect(
        FocusEffect.of(reopened.scenes.last.cameras.first)!.toJson(),
        effect.toJson(),
      );
      await editor.rebuild();
    } finally {
      await editor.close();
      await store.dispose();
    }
  });

  test(
    'hidden targets and missing IDs survive duplicate, toggles and reopening',
    () async {
      final store = ArtworkStore();
      final source = Scene(graphics: [graphic('a'), graphic('b', x: 600)]);
      final moves = FocusEffect.selection(
        id: 'f',
        targetIds: ['a', 'b'],
        start: 2,
      ).compile(source, ProjectSettings());
      final partial = source.copyWith(
        graphics: [graphic('b', x: 600, visible: false)],
        cameras: moves,
      );
      final editor = EditorCubit(
        store,
        project: DoodleProject(scenes: [partial]),
      );
      try {
        final targets = FocusTargets(partial, ['a', 'b']);
        expect(targets.canRefresh, false);
        expect(targets.hiddenCount, 1);
        expect(targets.missingCount, 1);
        final toggled = FocusEffect.setEnabled(partial, 'f', false);
        final enabled = FocusEffect.setEnabled(
          partial.copyWith(cameras: toggled),
          'f',
          true,
        );
        for (var i = 0; i < moves.length; i++) {
          expect(enabled[i].enabled, true);
          // The established toggle explicitly writes the disabled=false flag.
          expect(
            enabled[i].toJson()..remove('FlutterFocusDisabled'),
            moves[i].toJson(),
          );
        }
        final reopened = DoodleProject.decode(editor.state.project.encode());
        expect(
          reopened.scenes.single.cameras.map((m) => m.toJson()).toList(),
          moves.map((m) => m.toJson()).toList(),
        );
        editor.duplicateScene();
        final duplicated = FocusEffect.of(editor.state.scene.cameras.first)!;
        expect(duplicated.targetIds.first, 'a'); // historical missing reference
        expect(
          duplicated.targetIds.last,
          editor.state.scene.graphics.single.id,
        );
        expect(
          FocusTargets(editor.state.scene, duplicated.targetIds).missingCount,
          1,
        );
        editor.replaceScene(editor.state.scene.copyWith(graphics: []));
        editor.duplicateScene();
        expect(
          FocusTargets(
            editor.state.scene,
            FocusEffect.of(editor.state.scene.cameras.first)!.targetIds,
          ).missingCount,
          2,
        );
        await editor.rebuild();
      } finally {
        await editor.close();
        await store.dispose();
      }
    },
  );
  test(
    'missing-target camera scope remains playable with a translated status key',
    () async {
      final store = ArtworkStore(), scope = PlaybackScopeCubit();
      try {
        final source = Scene(graphics: [graphic('a')]);
        final moves = const FocusEffect(
          id: 'f',
          targetId: 'a',
          start: 2,
        ).compile(source, ProjectSettings());
        final scene = source.copyWith(graphics: [], cameras: moves);
        final plan = await ProjectPlan.build(
          DoodleProject(scenes: [scene]),
          store,
        );
        scope.reconcile(plan, scene.id, {});
        scope.chooseClip(
          PlaybackTarget.camera,
          scene.id,
          cameraId: moves.first.id,
        );
        expect(scope.state.playable, true);
        expect(scope.state.name, isEmpty);
        expect(scope.state.reason, 'Missing focus targets');
        expect(
          scope.state.range!.end,
          greaterThanOrEqualTo(FocusEffect.of(moves.first)!.end),
        );
      } finally {
        await scope.close();
        await store.dispose();
      }
    },
  );
  test('legacy entry hold return derive identical saved framing without live targets', () {
    final scene = Scene(graphics: [graphic('a', x: 200)]);
    final moves = const FocusEffect(
      id: 'f',
      targetId: 'a',
      start: 2,
    ).compile(scene, ProjectSettings());
    for (final move in moves) {
      final metadata =
          {
              ...(move.sourceJson[FocusEffect.key] as Map),
              'version': 1,
              'targetId': 'a',
            }
            ..remove('targetIds')
            ..remove('framing');
      final legacy = CameraMove.fromJson({
        ...move.toJson(),
        FocusEffect.key: metadata,
      });
      final effect = FocusEffect.of(legacy)!;
      expect(effect.framing!.center, Offset(moves.first.toX, moves.first.toY));
      expect(effect.framing!.zoom, moves.first.toZoom);
      final rebuilt = effect
          .copyWith(start: 10)
          .compile(Scene(), ProjectSettings());
      expect(rebuilt.first.toX, moves.first.toX);
      expect(rebuilt.first.toZoom, moves.first.toZoom);
    }
  });
}
