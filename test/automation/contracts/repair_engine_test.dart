import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/board_action.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/grip_track.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/features/automation/domain/auto_fix/repair_engine.dart';
import 'package:mbsketch/features/automation/domain/drawing_style.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ArtworkStore store;
  setUp(() {
    store = ArtworkStore();
    addTearDown(store.dispose);
  });

  Graphic label(String text, double x) => Graphic(
    text: text,
    name: text,
    x: x,
    y: 200,
    width: 140,
    height: 50,
    duration: 2,
  );
  Future<ProjectPlan> compile(List<Scene> scenes) =>
      ProjectPlan.build(DoodleProject(scenes: scenes), store);
  final overlap = {
    'scene': 1,
    'layer': 2,
    'otherLayer': 1,
    'code': 'textOverlap',
  };

  test('moves a colliding label while leaving source, locked peer and clocks untouched', () async {
    final first = label('A', 100).copyWith(locked: true);
    final second = label('B', 160);
    final plan = await compile([
      Scene(graphics: [first, second]),
    ]);
    final original = plan.project.toJson();
    final result = await prepareRepair(plan, store, [overlap], () => true);
    expect(result.changes.single['action'], 'moveLabel');
    expect((result.after['counts'] as Map)['composition'], 0);
    final graphics = result.plan.project.scenes.single.graphics;
    expect(graphics.first.toJson(), first.toJson());
    expect(graphics.last.id, second.id);
    expect(graphics.last.rect.overlaps(first.rect), isFalse);
    expect(result.plan.duration, plan.duration);
    expect(plan.project.toJson(), original);
    final repeated = await prepareRepair(result.plan, store, [
      overlap,
    ], () => true);
    expect(repeated.plan, same(result.plan));
  });

  test(
    'declines locked targets, stale requests and unsupported timing edits',
    () async {
      final plan = await compile([
        Scene(
          graphics: [label('A', 100), label('B', 160).copyWith(locked: true)],
        ),
      ]);
      final result = await prepareRepair(plan, store, [
        overlap,
        {...overlap, 'code': 'outsideSpeechClip', 'layer': 1},
        {...overlap, 'layer': -1},
        {...overlap, 'scene': 3},
      ], () => true);
      expect(result.plan, same(plan));
      expect(result.changes, isEmpty);
      await expectLater(
        prepareRepair(plan, store, [overlap], () => false),
        throwsA(isA<EditFailure>()),
      );
    },
  );

  test('leaves an overlapping anchor fixed across a continuity cut', () async {
    final anchor = label('B', 160);
    final copy = label(
      'B',
      160,
    ).copyWith(sourceJson: {boardKeepKey: anchor.id});
    final plan = await compile([
      Scene(graphics: [label('A', 100), anchor]),
      Scene(graphics: [copy]),
    ]);
    final result = await prepareRepair(plan, store, [overlap], () => true);
    expect(result.plan, same(plan));
    expect(result.changes, isEmpty);
  });

  test(
    'reframes two generated scenes while preserving authored cameras',
    () async {
      Scene scene(bool generated) => Scene(
        graphics: [label('A', 25), label('B', 700)],
        sourceJson: {predictiveGripKey: generated},
        cameras: [
          CameraMove(start: 0, end: 1),
          CameraMove(start: 3, end: 4, fromZoom: 1.5, toZoom: 1),
        ],
      );
      final plan = await compile([scene(true), scene(true), scene(false)]);
      final result = await prepareRepair(plan, store, [
        for (final (i, segment) in plan.segments.indexed)
          {
            'code': 'framing',
            'layer': 1,
            'scene': i + 1,
            'seconds': segment.contentStart + 2,
          },
      ], () => true);
      expect(result.changes.map((m) => m['scene']), [1, 2]);
      for (var i = 0; i < 2; i++) {
        final updated = result.plan.segments[i].plan;
        final moves = updated.scene.cameras;
        expect(moves.first.id, plan.project.scenes[i].cameras.first.id);
        expect(moves.first.toZoom, lessThan(1.5));
        expect(moves.first.toZoom, moves.last.fromZoom);
        expect(moves.last.end, 4);
        final view = gripViewport(updated, plan.project.settings.size, 2);
        expect(
          view.contains(updated.graphics.first.graphic.rect.topLeft),
          isTrue,
        );
      }
      expect(result.plan.project.scenes.last, same(plan.project.scenes.last));
    },
  );
}
