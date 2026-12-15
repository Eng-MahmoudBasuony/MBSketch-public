import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/export_timeline.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';

class CountingArtworkStore extends ArtworkStore {
  int loads = 0;
  @override
  Future<Artwork> load(Graphic graphic) {
    loads++;
    return super.load(graphic);
  }
}

const stroke =
    '<svg width="100" height="50" data-mbsketch-reveal="centerline"><path d="M0 0L100 50" fill="none" stroke="#0000ff" stroke-width="3"/></svg>';

DoodleProject fixture() => DoodleProject(
  settings: const ProjectSettings(showBrand: false),
  scenes: [
    Scene(
      id: 'first',
      graphics: [
        Graphic(id: 'a', svg: stroke, duration: 1),
        Graphic(id: 'b', svg: stroke, delay: .2, duration: 2),
        Graphic(id: 'hidden', visible: false),
      ],
    ),
    Scene(
      id: 'second',
      graphics: [Graphic(id: 'c', svg: stroke)],
    ),
  ],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late CountingArtworkStore store;
  setUp(() => store = CountingArtworkStore());
  tearDown(() => store.dispose());

  test('timing edits reuse artwork and unchanged scenes while recomputing all starts', () async {
    final source = fixture();
    final encoded = source.encode();
    final before = await ProjectPlan.build(source, store);
    final first = source.scenes.first;
    final next = source.copyWith(
      scenes: [
        first.copyWith(
          graphics: [
            first.graphics[0].copyWith(delay: .5, duration: 3),
            ...first.graphics.skip(1),
          ],
        ),
        source.scenes.last,
      ],
    );
    final paintOrder = before.segments.first.plan.paintOrder;
    store.loads = 0;
    final after = await ProjectPlan.build(next, store, previous: before);
    expect(store.loads, 0);
    expect(after.segments.last.plan, same(before.segments.last.plan));
    expect(after.segments.last.start, before.segments.last.start + 2.5);
    expect(after.segments.first.plan.graphics.map((g) => g.start), [.5, 3.7]);
    expect(
      after.segments.first.plan.graphics.first.artwork,
      same(paintOrder.first.artwork),
    );
    expect(
      after.segments.first.plan.graphics.first.centerlineInk,
      same(paintOrder.first.centerlineInk),
    );
    expect(
      after.segments.first.plan.paintOrder.first.graphic,
      same(next.scenes.first.graphics.first),
    );
    expect(source.encode(), encoded);
    expect(DoodleProject.decode(next.encode()).encode(), next.encode());
  });

  test('artwork changes reload only their element; hidden, inserted and reordered graphics remain exact', () async {
    final source = fixture();
    final before = await ProjectPlan.build(source, store);
    final g = source.scenes.first.graphics;
    final next = source.copyWith(
      scenes: [
        source.scenes.first.copyWith(
          graphics: [
            g[1],
            g[0].copyWith(svg: stroke.replaceAll('#0000ff', '#ff0000')),
            g[2].copyWith(visible: true, svg: stroke),
            Graphic(id: 'new', svg: stroke),
          ],
        ),
        source.scenes.last,
      ],
    );
    store.loads = 0;
    final after = await ProjectPlan.build(next, store, previous: before);
    expect(store.loads, 3);
    expect(after.segments.first.plan.graphics.map((g) => g.graphic.id), [
      'b',
      'a',
      'hidden',
      'new',
    ]);
    expect(
      after.segments.first.plan.graphics[1].centerlineInk!.color,
      const Color(0xffff0000),
    );
    expect(
      after.segments.first.plan.graphics.first.artwork,
      same(before.segments.first.plan.graphics[1].artwork),
    );
  });

  test(
    'entrance and artwork-store changes invalidate compiled reuse',
    () async {
      final source = fixture();
      final before = await ProjectPlan.build(source, store);
      store.loads = 0;
      final next = source.copyWith(
        settings: source.settings.copyWith(entrance: Entrance.fadeIn),
      );
      final after = await ProjectPlan.build(next, store, previous: before);
      expect(store.loads, 3);
      expect(after.segments.last.plan, isNot(same(before.segments.last.plan)));
      final other = CountingArtworkStore();
      try {
        final separate = await ProjectPlan.build(
          source,
          other,
          previous: before,
        );
        expect(other.loads, 3);
        expect(
          separate.segments.first.plan.graphics.first.artwork,
          isNot(same(before.segments.first.plan.graphics.first.artwork)),
        );
      } finally {
        await other.dispose();
      }
    },
  );

  test('geometry and compositing changes recompute paint order, not cached vector masks', () async {
    final source = fixture();
    final before = await ProjectPlan.build(source, store);
    before.segments.first.plan.paintOrder;
    final first = source.scenes.first;
    final next = source.copyWith(
      scenes: [
        first.copyWith(
          graphics: [
            first.graphics.first.copyWith(
              x: 120,
              sourceJson: const {'FlutterReferenceCompositing': 'layerOrder'},
            ),
            ...first.graphics.skip(1),
          ],
        ),
        source.scenes.last,
      ],
    );
    final after = await ProjectPlan.build(next, store, previous: before);
    expect(after.segments.first.plan.orderedGraphics, isNull);
    expect(after.segments.first.plan.paintOrder.first.graphic.x, 120);
  });

  test('incremental and full plans produce identical intermediate preview and export pixels', () async {
    final source = fixture();
    final before = await ProjectPlan.build(source, store);
    before.segments.first.plan.paintOrder;
    final first = source.scenes.first;
    final next = source.copyWith(
      scenes: [
        first.copyWith(
          graphics: [
            first.graphics.first.copyWith(delay: .3, duration: .7),
            ...first.graphics.skip(1),
          ],
        ),
        source.scenes.last,
      ],
    );
    final reused = await ProjectPlan.build(next, store, previous: before);
    final rebuilt = await ProjectPlan.build(next, store);
    final renderer = DoodleRenderer(store);
    for (final time in [0.0, .3, .65, 1.0, 2.0, reused.duration]) {
      for (final preview in [true, false]) {
        Future<List<int>> pixels(ProjectPlan plan) async {
          final recorder = PictureRecorder();
          final index = plan.indexAt(time);
          final segment = plan.segments[index];
          renderer.paintProject(
            Canvas(recorder),
            const Size(240, 135),
            plan,
            time,
            hideHand: true,
            usePreviewCache: preview,
            exportSample: preview
                ? null
                : ExportSample(
                    time,
                    sceneIndex: index,
                    sceneTime: (time - segment.contentStart).clamp(
                      0,
                      segment.plan.duration,
                    ),
                    hideHand: true,
                  ),
          );
          final picture = recorder.endRecording();
          final image = await picture.toImage(240, 135);
          try {
            return (await image.toByteData())!.buffer.asUint8List();
          } finally {
            image.dispose();
            picture.dispose();
          }
        }

        expect(
          await pixels(reused),
          await pixels(rebuilt),
          reason: '$time preview=$preview',
        );
      }
    }
  });

  test(
    'superseded builds stay cancelled even with reusable scene plans',
    () async {
      final source = fixture();
      final before = await ProjectPlan.build(source, store);
      expect(
        ProjectPlan.build(
          source,
          store,
          previous: before,
          isCurrent: () => false,
        ),
        throwsA(isA<PlanBuildCancelled>()),
      );
    },
  );

  test(
    'editor timing commits retain exact source through Undo and Redo',
    () async {
      final source = fixture();
      final editor = EditorCubit(store, project: source);
      try {
        await editor.rebuild();
        final oldPlan = editor.state.plan!;
        editor.updateGraphic(
          source.scenes.first.graphics.first.copyWith(delay: .5),
        );
        await editor.stream.firstWhere(
          (s) => !s.busy && identical(s.plan?.project, s.project),
        );
        final applied = editor.state.project;
        expect(
          editor.state.plan!.segments.last.plan,
          same(oldPlan.segments.last.plan),
        );
        editor.undo();
        await editor.stream.firstWhere(
          (s) => !s.busy && identical(s.plan?.project, s.project),
        );
        expect(editor.state.project, same(source));
        editor.redo();
        await editor.stream.firstWhere(
          (s) => !s.busy && identical(s.plan?.project, s.project),
        );
        expect(editor.state.project, same(applied));
      } finally {
        await editor.close();
      }
    },
  );
  test('camera, holds and transition changes retain artwork but update their timeline', () async {
    final source = fixture();
    final before = await ProjectPlan.build(source, store);
    final next = source.copyWith(
      settings: source.settings.copyWith(
        transition: Transition.crossfade,
        transitionDuration: .8,
      ),
      scenes: [
        source.scenes.first.copyWith(
          holdDuration: 2,
          cameras: [CameraMove(start: 1, end: 10)],
        ),
        source.scenes.last,
      ],
    );
    store.loads = 0;
    final after = await ProjectPlan.build(next, store, previous: before);
    expect(store.loads, 0);
    expect(after.segments.first.plan.duration, 12);
    expect(after.segments.last.start, 12);
    expect(after.segments.last.transitionDuration, .8);
    expect(
      after.segments.first.plan.cameraTimeline
          .resolve(const Size(960, 540), 5)
          .scale,
      CameraTimeline(next.scenes.first.cameras)
          .resolve(const Size(960, 540), 5)
          .scale,
    );
    expect(after.segments.last.plan, same(before.segments.last.plan));
  });

  test('duplicate element IDs conservatively reload changed entries without losing either', () async {
    final source = DoodleProject(
      scenes: [
        Scene(
          graphics: [
            Graphic(id: 'duplicate', svg: stroke),
            Graphic(
              id: 'duplicate',
              svg: stroke.replaceAll('#0000ff', '#ff0000'),
            ),
          ],
        ),
      ],
    );
    final before = await ProjectPlan.build(source, store);
    final first = source.scenes.first;
    final next = source.copyWith(
      scenes: [
        first.copyWith(
          graphics: [
            first.graphics.first.copyWith(delay: .5),
            first.graphics.last,
          ],
        ),
      ],
    );
    store.loads = 0;
    final after = await ProjectPlan.build(next, store, previous: before);
    expect(store.loads, 1);
    expect(after.segments.first.plan.graphics.length, 2);
    expect(
      after.segments.first.plan.graphics.map((g) => g.centerlineInk!.color),
      [const Color(0xff0000ff), const Color(0xffff0000)],
    );
  });
  test(
    'a disposed artwork owner cannot lend resources to a reused plan',
    () async {
      final source = fixture();
      final before = await ProjectPlan.build(source, store);
      await store.dispose();
      expect(
        ProjectPlan.build(source, store, previous: before),
        throwsStateError,
      );
      expect(
        ScenePlan.build(
          source.scenes.first,
          source.settings,
          store,
          previous: before.segments.first.plan,
        ),
        throwsStateError,
      );
    },
  );
}
