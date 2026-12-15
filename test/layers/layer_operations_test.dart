import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/drawing_order/domain/drawing_order_policy.dart';
import 'package:mbsketch/features/layers/presentation/layer_move/layer_move_cubit.dart';
import 'package:mbsketch/features/layers/presentation/layer_panel/layer_panel_cubit.dart';
import 'package:mbsketch/features/layers/domain/layer_operations.dart';
import 'package:mbsketch/features/layers/presentation/layer_panel/layer_reveal_intent.dart';
import 'package:mbsketch/features/scene_sync/domain/sync_document.dart';

const svg =
    '<svg width="10" height="10"><path d="M0 0L10 10" stroke="black"/></svg>';
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  List<Graphic> graphics() => [
    for (var i = 0; i < 6; i++)
      Graphic(
        id: 'g$i',
        name: 'Layer $i',
        svg: svg,
        delay: i * .5,
        duration: i + 1,
        locked: i == 3,
        visible: i != 2,
        sourceJson: {'Unknown': i},
      ),
  ];
  test(
    'noncontiguous block insertion retains every ID and both relative orders',
    () {
      final source = graphics();
      expect(
        LayerOperations.move(
          source,
          {'g1', 'g3'},
          LayerPlacement.after,
          reference: 'g4',
        ),
        ['g0', 'g2', 'g4', 'g1', 'g3', 'g5'],
      );
      expect(
        LayerOperations.move(
          source,
          {'g1', 'g3'},
          LayerPlacement.before,
          reference: 'g0',
        ),
        ['g1', 'g3', 'g0', 'g2', 'g4', 'g5'],
      );
      expect(
        LayerOperations.move(
          source,
          {'g1'},
          LayerPlacement.before,
          reference: 'g1',
        ),
        isNull,
      );
      expect(
        LayerOperations.move(source, {'missing'}, LayerPlacement.first),
        isNull,
      );
      expect(
        LayerOperations.move(
          source,
          {'g1'},
          LayerPlacement.position,
          position: 0,
        ),
        isNull,
      );
      expect(LayerOperations.move(source, {}, LayerPlacement.first), isNull);
    },
  );
  test('groups expand once and keep hidden/locked list members without changing legacy moves', () {
    final source = graphics();
    source[0] = source[0].copyWith(groupId: 'pair');
    source[2] = source[2].copyWith(groupId: 'pair');
    expect(LayerOperations.move(source, {'g0'}, LayerPlacement.last), [
      'g1',
      'g3',
      'g4',
      'g5',
      'g0',
      'g2',
    ]);
    expect(DrawingOrderPolicy.move(source.map((g) => g.id).toList(), 2, 0), [
      'g2',
      'g0',
      'g1',
      'g3',
      'g4',
      'g5',
    ]);
  });
  test('gap arithmetic handles selection around a destination and rejects invalid permutations', () {
    for (var mask = 1; mask < 64; mask++) {
      final source = graphics().map((g) => g.id).toList();
      final set = {
        for (var i = 0; i < 6; i++)
          if (mask & (1 << i) != 0) 'g$i',
      };
      for (var gap = 0; gap <= 6; gap++) {
        final result = DrawingOrderPolicy.moveBlock(source, set, gap)!;
        expect(DrawingOrderPolicy.validatePermutation(source, result), isTrue);
        expect(result.where(set.contains), source.where(set.contains));
        expect(
          result.where((id) => !set.contains(id)),
          source.where((id) => !set.contains(id)),
        );
      }
    }
    expect(DrawingOrderPolicy.moveBlock(['a', 'a'], {'a'}, 0), isNull);
  });
  test(
    'batch timing is additive or explicit replacement, bounded and no-op safe',
    () {
      final g = graphics()[3];
      final next = LayerOperations.patch(
        g,
        LayerProperty.delay,
        .5,
        adjustment: LayerAdjustment.add,
      );
      expect(next.delay, g.delay + .5);
      expect(next.locked, g.locked);
      expect(next.visible, g.visible);
      expect(next.sourceJson, same(g.sourceJson));
      expect(next.width, g.width);
      expect(
        LayerOperations.patch(g, LayerProperty.delay, double.nan),
        same(g),
      );
      expect(
        LayerOperations.patch(g, LayerProperty.duration, 4000).duration,
        3600,
      );
      final zero = g.copyWith(delay: 0);
      expect(LayerOperations.patch(zero, LayerProperty.delay, -5), same(zero));
    },
  );
  test(
    'numeric destination is the final first drawing position of the block',
    () {
      final source = graphics();
      for (var position = 1; position <= 5; position++) {
        final result = LayerOperations.move(
          source,
          {'g0', 'g2'},
          LayerPlacement.position,
          position: position,
        )!;
        expect(result.indexOf('g0'), position - 1);
        expect(result.indexOf('g2'), position);
      }
      expect(
        LayerOperations.move(
          source,
          {'g0', 'g2'},
          LayerPlacement.position,
          position: 6,
        ),
        isNull,
      );
      expect(
        LayerOperations.move(source, {'g0', 'missing'}, LayerPlacement.first),
        isNull,
      );
    },
  );
  test('extreme geometry stays finite and retains image proportions', () {
    final graphic = Graphic(id: 'g', svg: svg, width: 2, height: 4);
    expect(
      LayerOperations.patch(
        graphic,
        LayerProperty.rotation,
        1e308,
      ).rotation.isFinite,
      isTrue,
    );
  });
  test(
    'reversed row drag moves all selected members once in both directions',
    () async {
      final art = ArtworkStore();
      final original = DoodleProject(scenes: [Scene(graphics: graphics())]);
      final editor = EditorCubit(art, project: original);
      editor.selectGraphics({'g1', 'g3'});
      editor.reorderLayerRows(4, 0);
      expect(editor.state.scene.graphics.map((g) => g.id), [
        'g0',
        'g2',
        'g4',
        'g5',
        'g1',
        'g3',
      ]);
      editor.undo();
      expect(editor.state.project, same(original));
      expect(editor.canUndo, isFalse);
      editor.selectGraphics({'g1', 'g3'});
      editor.reorderLayerRows(2, 5);
      expect(editor.state.scene.graphics.map((g) => g.id), [
        'g1',
        'g3',
        'g0',
        'g2',
        'g4',
        'g5',
      ]);
      editor.undo();
      expect(editor.state.project, same(original));
      await editor.close();
      await art.dispose();
    },
  );
  test(
    'batch timing retains synchronization pins and unknown fields',
    () async {
      const cue = SyncCue(
        id: 'g0',
        graphicId: 'g0',
        start: 4,
        duration: 1,
        firstWord: 0,
        lastWord: 1,
        pinEmphasis: true,
      );
      final art = ArtworkStore();
      final source = graphics();
      source[0] = source[0].copyWith(
        sourceJson: {
          'Unknown': 'preserved',
          graphicSyncKey: {'cue': cue.toJson()},
        },
      );
      final project = DoodleProject(scenes: [Scene(graphics: source)]);
      final editor = EditorCubit(art, project: project);
      editor.adjustLayers(
        {'g0'},
        LayerProperty.delay,
        .5,
        adjustment: LayerAdjustment.add,
      );
      final next = editor.state.scene.graphics.first;
      final metadata = next.sourceJson[graphicSyncKey] as Map;
      final pinned = SyncCue.fromJson(
        Map<String, dynamic>.from(metadata['cue'] as Map),
      );
      expect(pinned.pinStart, isTrue);
      expect(pinned.pinEmphasis, isTrue);
      expect(pinned.start, 4.5);
      expect(next.sourceJson['Unknown'], 'preserved');
      editor.undo();
      expect(editor.state.project, same(project));
      await editor.close();
      await art.dispose();
    },
  );
  for (final stale in [false, true]) {
    test('move draft apply/history/stale $stale', () async {
      final art = ArtworkStore();
      final original = DoodleProject(
        sourceJson: const {'Approved': 'yes'},
        music: const AudioClip(name: 'music', data: 'original'),
        scenes: [Scene(id: 'scene', graphics: graphics())],
      );
      final e = EditorCubit(art, project: original);
      e.selectGraphics({'g1', 'g3'});
      final draft = LayerMoveCubit(e);
      draft.choose(LayerPlacement.after, reference: 'g4');
      expect(e.state.project, same(original));
      expect(e.canUndo, isFalse);
      if (stale) e.reorderGraphic(0, 1);
      final before = e.state.project;
      expect(draft.apply(), !stale);
      if (stale) {
        expect(e.state.project, same(before));
        expect(draft.state.error, isNotNull);
      } else {
        final changed = e.state.project;
        expect(e.state.scene.graphics.map((g) => g.id), [
          'g0',
          'g2',
          'g4',
          'g1',
          'g3',
          'g5',
        ]);
        expect(changed.sourceJson, original.sourceJson);
        expect(changed.music, same(original.music));
        for (final g in e.state.scene.graphics) {
          expect(
            g,
            same(
              original.scenes.single.graphics.firstWhere((v) => v.id == g.id),
            ),
          );
        }
        final reopened = DoodleProject.decode(changed.encode());
        expect(
          reopened.scenes.single.graphics.map((g) => g.id),
          e.state.scene.graphics.map((g) => g.id),
        );
        e.undo();
        expect(e.state.project, same(original));
        e.redo();
        expect(e.state.project, same(changed));
      }
      await draft.close();
      await e.close();
      await art.dispose();
    });
  }
  test('selection range and inspection never mutate documents or plan; batch commits once', () async {
    final art = ArtworkStore();
    final e = EditorCubit(
      art,
      project: DoodleProject(scenes: [Scene(graphics: graphics())]),
    );
    final reveal = LayerRevealIntent(), panel = LayerPanelCubit(e, reveal);
    final source = e.state.project;
    panel.select('g1');
    panel.select('g4', range: true);
    expect(e.state.selection, {'g1', 'g2', 'g3', 'g4'});
    panel.inspect('g3');
    panel.search('Layer');
    panel.tab(LayerInspectorTab.position);
    expect(e.state.project, same(source));
    expect(e.canUndo, isFalse);
    expect(e.state.plan, isNull);
    panel.select('g1');
    panel.select('g4', range: true, rangeOrder: ['g1', 'g3', 'g4']);
    expect(e.state.selection, {'g1', 'g3', 'g4'});
    panel.select('g1');
    panel.select('g4', range: true);
    e.adjustLayers(
      e.state.selection,
      LayerProperty.delay,
      .5,
      adjustment: LayerAdjustment.add,
    );
    final changed = e.state.project;
    expect(e.state.scene.graphics[0], same(source.scenes.single.graphics[0]));
    for (var i = 1; i <= 4; i++) {
      expect(
        e.state.scene.graphics[i].delay,
        source.scenes.single.graphics[i].delay + .5,
      );
    }
    e.undo();
    expect(e.state.project, same(source));
    expect(e.canUndo, isFalse);
    e.redo();
    expect(e.state.project, same(changed));
    await panel.close();
    reveal.dispose();
    await e.close();
    await art.dispose();
  });
}
