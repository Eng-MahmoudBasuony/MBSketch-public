import 'dart:convert';
import 'dart:ui' as ui;

import 'package:archive/archive.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/drawing_order/presentation/order_editor/drawing_order_cubit.dart';
import 'package:mbsketch/features/drawing_order/presentation/order_editor/drawing_order_preview.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';

const redSvg =
    '<svg width="100" height="100"><rect width="100" height="100" fill="red"/></svg>';
const blueSvg =
    '<svg width="100" height="100"><rect width="100" height="100" fill="blue"/></svg>';
Future<void> ready(EditorCubit e) async {
  if (e.state.busy) await e.stream.firstWhere((s) => !s.busy);
  expect(e.state.error, isNull);
}

List<String> ids(EditorCubit e) =>
    e.state.scene.graphics.map((g) => g.id).toList();
DrawingOrderCommitResult apply(
  EditorCubit e,
  List<String> result, {
  List<String>? source,
  int? epoch,
}) => e.applyDrawingOrder(
  sceneId: e.state.scene.id,
  documentEpoch: epoch ?? e.documentEpoch,
  sourceOrder: source ?? ids(e),
  resultOrder: result,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'duplicate document IDs produce draft validation error without mutation',
    () async {
      final art = ArtworkStore();
      final e = EditorCubit(
        art,
        project: DoodleProject(
          scenes: [
            Scene(
              graphics: [
                Graphic(id: 'duplicate'),
                Graphic(id: 'duplicate'),
              ],
            ),
          ],
        ),
      );
      final d = DrawingOrderCubit(e);
      try {
        final original = e.state.project;
        d.begin(DrawingOrderScope.scene);
        expect(d.state.active, isFalse);
        expect(d.state.errorKey, 'Drawing order contains duplicate elements.');
        expect(e.state.project, same(original));
        expect(e.canUndo, isFalse);
      } finally {
        await d.close();
        await e.close();
        await art.dispose();
      }
    },
  );

  test('shared commit rejects invalid/stale/no-op and is one reversible history step', () async {
    final art = ArtworkStore();
    final e = EditorCubit(
      art,
      project: DoodleProject(
        scenes: [
          Scene(
            graphics: [
              Graphic(id: 'a', svg: redSvg),
              Graphic(id: 'b', svg: blueSvg),
              Graphic(id: 'c', svg: redSvg),
            ],
          ),
        ],
      ),
    );
    try {
      await e.rebuild();
      final original = e.state.project;
      expect(apply(e, ['a', 'b', 'c']), DrawingOrderCommitResult.unchanged);
      expect(e.canUndo, isFalse);
      expect(identical(e.state.project, original), isTrue);
      for (final invalid in [
        ['a', 'a', 'c'],
        ['a', 'b'],
        ['a', 'b', 'unknown'],
      ]) {
        expect(apply(e, invalid), DrawingOrderCommitResult.invalid);
      }
      expect(
        apply(e, ['c', 'b', 'a'], source: ['c', 'b', 'a']),
        DrawingOrderCommitResult.stale,
      );
      expect(e.canUndo, isFalse);
      expect(apply(e, ['c', 'a', 'b']), DrawingOrderCommitResult.applied);
      await ready(e);
      expect(ids(e), ['c', 'a', 'b']);
      e.undo();
      await ready(e);
      expect(ids(e), ['a', 'b', 'c']);
      expect(e.canUndo, isFalse);
      e.redo();
      await ready(e);
      expect(ids(e), ['c', 'a', 'b']);
      final epoch = e.documentEpoch;
      e.load(e.state.project);
      await ready(e);
      expect(
        apply(e, ['a', 'b', 'c'], epoch: epoch),
        DrawingOrderCommitResult.stale,
      );
      expect(e.canUndo, isFalse);
      e.reorderGraphic(0, 0);
      expect(e.canUndo, isFalse);
      e.reorderGraphic(0, 2);
      await ready(e);
      expect(ids(e), ['a', 'b', 'c']);
      e.undo();
      await ready(e);
      expect(ids(e), ['c', 'a', 'b']);
    } finally {
      await e.close();
      await art.dispose();
    }
  });

  test('draft uses current references, preserves metadata/timing/audio/camera and JSON reopen', () async {
    final art = ArtworkStore();
    final camera = CameraMove(
      id: 'camera',
      start: .4,
      end: 3,
      fromZoom: 1,
      toZoom: 1.1,
    );
    const voice = AudioClip(
      name: 'voice',
      data: 'AA==',
      trimStart: .2,
      trimEnd: 2,
      volume: .4,
    );
    final a = Graphic(
      id: 'a',
      svg: redSvg,
      groupId: 'group',
      delay: .2,
      duration: 1.1,
    );
    final h = Graphic(id: 'hidden', svg: blueSvg, visible: false, duration: 4);
    final b = Graphic(
      id: 'b',
      svg: blueSvg,
      groupId: 'group',
      locked: true,
      delay: .3,
      duration: 1.2,
    );
    final c = Graphic(id: 'c', svg: redSvg, delay: .4, duration: 1.3);
    final e = EditorCubit(
      art,
      project: DoodleProject(
        scenes: [
          Scene(
            graphics: [a, h, b, c],
            cameras: [camera],
            voiceover: voice,
            holdDuration: 2,
          ),
        ],
      ),
    );
    final d = DrawingOrderCubit(e);
    try {
      await e.rebuild();
      d.begin(DrawingOrderScope.scene);
      d.choose('c');
      d.choose('b');
      expect(d.state.resultIds, ['c', 'hidden', 'a', 'b']);
      expect(d.state.remainingCount, 0);
      final updated = a.copyWith(x: 42, color: 0xff112233);
      e.updateGraphic(updated);
      await ready(e);
      expect(d.validate(), isTrue);
      final current = {for (final g in e.state.scene.graphics) g.id: g};
      expect(
        apply(
          e,
          d.state.resultIds,
          source: d.state.sourceIds,
          epoch: d.state.documentEpoch,
        ),
        DrawingOrderCommitResult.applied,
      );
      await ready(e);
      for (final g in e.state.scene.graphics) {
        expect(identical(g, current[g.id]), isTrue);
      }
      expect(e.state.scene.cameras.single, same(camera));
      expect(e.state.scene.voiceover, same(voice));
      expect(e.state.scene.holdDuration, 2);
      expect(e.state.scene.graphics[1].visible, isFalse);
      expect(e.state.scene.graphics.last.locked, isTrue);
      expect(e.state.scene.graphics.last.groupId, 'group');
      final plan = e.state.plan!.segments.single.plan;
      expect(plan.graphics.map((g) => g.graphic.id), ['c', 'a', 'b']);
      expect(plan.graphics[0].start, closeTo(.4, 1e-9));
      expect(plan.graphics[1].start, closeTo(1.9, 1e-9));
      expect(plan.graphics[2].start, closeTo(3.3, 1e-9));
      final reopened = DoodleProject.decode(e.state.project.encode());
      expect(reopened.scenes.single.graphics.map((g) => g.id), [
        'c',
        'hidden',
        'a',
        'b',
      ]);
      final reopenedJson = reopened.scenes.single.toJson()..remove('Index');
      expect(reopenedJson, e.state.scene.toJson());
    } finally {
      await d.close();
      await e.close();
      await art.dispose();
    }
  });

  test(
    'temporary preview leaves history untouched and rejects late changes/close',
    () async {
      final art = ArtworkStore();
      final e = EditorCubit(
        art,
        project: DoodleProject(
          scenes: [
            Scene(
              graphics: [
                Graphic(id: 'a', svg: redSvg),
                Graphic(id: 'b', svg: blueSvg),
              ],
            ),
          ],
        ),
      );
      final d = DrawingOrderCubit(e);
      try {
        await e.rebuild();
        d.begin(DrawingOrderScope.scene);
        d.choose('b');
        final original = e.state.project;
        final preview = await buildDrawingOrderPreview(e, d);
        expect(
          preview!.segments.single.plan.graphics.map((g) => g.graphic.id),
          ['b', 'a'],
        );
        expect(identical(e.state.project, original), isTrue);
        expect(e.canUndo, isFalse);
        final pending = buildDrawingOrderPreview(e, d);
        d.reset();
        expect(await pending, isNull);
        d.choose('b');
        final cancelled = buildDrawingOrderPreview(e, d);
        d.cancel();
        expect(await cancelled, isNull);
        d.begin(DrawingOrderScope.scene);
        final closed = buildDrawingOrderPreview(e, d);
        await d.close();
        expect(await closed, isNull);
      } finally {
        if (!d.isClosed) await d.close();
        await e.close();
        await art.dispose();
      }
    },
  );

  test('shared intermediate/final preview/export PNG ZIP preserves RTL LTR arrows frames alpha and overlap', () async {
    final art = ArtworkStore();
    final english = base64Encode(
      (await rootBundle.load('assets/fonts/NotoSans-Regular.ttf')).buffer
          .asUint8List(),
    );
    final arabic = base64Encode(
      (await rootBundle.load('assets/fonts/NotoSansArabic.ttf')).buffer
          .asUint8List(),
    );
    final graphics = [
      Graphic(
        id: 'red',
        svg: redSvg,
        x: 80,
        y: 80,
        width: 100,
        height: 100,
        duration: .5,
      ),
      Graphic(
        id: 'blue',
        svg: blueSvg,
        x: 80,
        y: 80,
        width: 100,
        height: 100,
        duration: .5,
      ),
      Graphic(
        id: 'frame',
        svg: '<svg width="150" height="100"><rect x="2" y="2" width="146" height="96" fill="white" stroke="black" stroke-width="3"/><path d="M10 50 L130 50 L115 35 M130 50 L115 65" fill="none" stroke="black" stroke-width="3"/></svg>',
        x: 210,
        y: 80,
        width: 150,
        height: 100,
        duration: .5,
      ),
      Graphic(
        id: 'en',
        text: 'Hello 123',
        fontData: english,
        x: 80,
        y: 220,
        width: 200,
        height: 60,
        duration: .5,
      ),
      Graphic(
        id: 'ar',
        text: 'مرحبا بالعالم',
        font: 'Noto Sans Arabic',
        fontData: arabic,
        x: 310,
        y: 220,
        width: 220,
        height: 60,
        duration: .5,
      ),
    ];
    final e = EditorCubit(
      art,
      project: DoodleProject(
        settings: const ProjectSettings(
          boardBackground: BoardBackground.transparent,
          hand: 4,
        ),
        scenes: [Scene(graphics: graphics)],
      ),
    );
    final d = DrawingOrderCubit(e);
    try {
      await e.rebuild();
      d.begin(DrawingOrderScope.scene);
      d.choose('blue');
      final draft = await buildDrawingOrderPreview(e, d);
      expect(
        apply(e, d.state.resultIds, source: d.state.sourceIds),
        DrawingOrderCommitResult.applied,
      );
      await ready(e);
      final archive = Archive();
      final rawFrames = <List<int>>[];
      Future<List<int>> paint(
        ProjectPlan plan,
        double time,
        bool preview,
      ) async {
        final recorder = ui.PictureRecorder();
        DoodleRenderer(art).paintProject(
          ui.Canvas(recorder),
          const ui.Size(480, 270),
          plan,
          time,
          hideHand: true,
          usePreviewCache: preview,
        );
        final picture = recorder.endRecording();
        final image = await picture.toImage(480, 270);
        try {
          return (await image.toByteData())!.buffer.asUint8List().toList();
        } finally {
          image.dispose();
          picture.dispose();
        }
      }

      var index = 0;
      for (final time in [.25, .75, 1.4, 2.2, e.state.plan!.duration]) {
        final expected = await paint(draft!, time, true);
        expect(await paint(e.state.plan!, time, true), expected);
        expect(await paint(e.state.plan!, time, false), expected);
        final image = await DoodleRenderer(art)
            .frame(e.state.plan!, time, scale: .5, hideHand: true);
        try {
          final raw = (await image.toByteData())!.buffer.asUint8List().toList();
          final png = (await image.toByteData(format: ui.ImageByteFormat.png))!
              .buffer
              .asUint8List();
          archive.addFile(
            ArchiveFile(
              'frame_${index.toString().padLeft(4, '0')}.png',
              png.length,
              png,
            ),
          );
          rawFrames.add(raw);
          expect(image.width, 480);
          expect(image.height, 270);
          expect(raw[3], 0);
        } finally {
          image.dispose();
        }
        index++;
      }
      final decoded = ZipDecoder().decodeBytes(ZipEncoder().encode(archive));
      expect(decoded.length, 5);
      for (var i = 0; i < decoded.length; i++) {
        expect(decoded[i].name, 'frame_${i.toString().padLeft(4, '0')}.png');
        final codec = await ui.instantiateImageCodec(decoded[i].content);
        final frame = await codec.getNextFrame();
        try {
          expect(frame.image.width, 480);
          expect(frame.image.height, 270);
          expect(
            (await frame.image.toByteData())!.buffer.asUint8List(),
            rawFrames[i],
          );
        } finally {
          frame.image.dispose();
          codec.dispose();
        }
      }
      // Deliberate overlapping ordinary drawings retain source-sequence compositing.
      final finalBytes = rawFrames.last;
      final at = (60 * 480 + 60) * 4;
      expect(finalBytes.sublist(at, at + 4), [255, 0, 0, 255]);
    } finally {
      await d.close();
      await e.close();
      await art.dispose();
    }
  });
}
