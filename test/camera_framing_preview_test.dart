import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/features/camera_workspace/presentation/camera_editor/widgets/camera_canvas.dart';
import 'package:mbsketch/features/camera_workspace/presentation/camera_editor/camera_draft_cubit.dart';
import 'package:mbsketch/features/camera_workspace/domain/camera_frame_geometry.dart';

void main() {
  for (final corner in CameraFrameCorner.values) {
    test('resize $corner keeps opposite corner and aspect at all scales', () {
      for (final factor in [.2, 1.0, 3.0]) {
        final canvas = Size(640, 360) * factor;
        final initial = Rect.fromLTWH(
          100 * factor,
          80 * factor,
          320 * factor,
          180 * factor,
        );
        final next = CameraFrameGeometry.resize(
          initial,
          corner,
          Offset(30, 40) * factor,
          canvas,
        );
        expect(next.width / next.height, closeTo(canvas.aspectRatio, 1e-9));
        final left =
            corner == CameraFrameCorner.topLeft ||
            corner == CameraFrameCorner.bottomLeft;
        final top =
            corner == CameraFrameCorner.topLeft ||
            corner == CameraFrameCorner.topRight;
        expect(
          left ? next.right : next.left,
          closeTo(left ? initial.right : initial.left, 1e-9),
        );
        expect(
          top ? next.bottom : next.top,
          closeTo(top ? initial.bottom : initial.top, 1e-9),
        );
      }
    });
  }
  test(
    'corner crossing stays positive; wheel zoom stays finite and reversible',
    () {
      final next = CameraFrameGeometry.resize(
        const Rect.fromLTWH(0, 0, 100, 50),
        CameraFrameCorner.bottomRight,
        const Offset(-500, -500),
        const Size(200, 100),
      );
      expect(next.width, greaterThan(0));
      final zoom = CameraFrameGeometry.scrollZoom(2, -80);
      expect(zoom, greaterThan(2));
      expect(CameraFrameGeometry.scrollZoom(2, -10000), lessThan(3));
      expect(CameraFrameGeometry.scrollZoom(zoom, 80), closeTo(2, 1e-9));
    },
  );
  testWidgets(
    'late artwork is visible in framing preview; playback retains timed reveal and source',
    (tester) async {
      final store = ArtworkStore();
      addTearDown(store.dispose);
      const settings = ProjectSettings(
        videoWidth: 320,
        videoHeight: 180,
        showBrand: false,
      );
      final graphic = Graphic(
        id: 'late',
        x: 120,
        y: 60,
        width: 80,
        height: 60,
        delay: 10,
        duration: 2,
        svg: '<svg width="80" height="60"><rect width="80" height="60" fill="#ff0000"/></svg>',
      );
      final camera = CameraMove(
        start: 0,
        end: 2,
        fromX: 160,
        fromY: 90,
        toX: 160,
        toY: 90,
        toZoom: 2,
      );
      final scene = Scene(graphics: [graphic], cameras: [camera]);
      final source = await tester.runAsync(
        () => ScenePlan.build(scene, settings, store),
      );
      final draft = CameraDraftCubit(
        scene: scene,
        settings: settings,
        sourcePlan: source!,
        targets: [graphic.id],
        original: camera,
      );
      final clock = ValueNotifier<double>(1);
      addTearDown(clock.dispose);
      addTearDown(draft.close);
      const key = ValueKey('pixels');
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RepaintBoundary(
              key: key,
              child: CameraCanvas(
                draft: draft,
                renderer: DoodleRenderer(store),
                clock: clock,
                previewing: true,
              ),
            ),
          ),
        ),
      );
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(key),
      );
      for (final mode in CameraCreationMode.values) {
        draft.mode(mode);
        await tester.pump();
        for (final time in [0.0, 1.0, 2.0]) {
          clock.value = time;
          await tester.pump();
          await tester.runAsync(() async {
            final image = await boundary.toImage();
            final data = (await image.toByteData(
              format: ui.ImageByteFormat.rawRgba,
            ))!;
            expect(
              List.generate(image.width * image.height, (i) => i)
                  .where(
                    (i) =>
                        data.getUint8(i * 4) > 200 &&
                        data.getUint8(i * 4 + 1) < 50,
                  )
                  .length,
              greaterThan(100),
            );
            image.dispose();
          });
        }
      }
      draft.mode(CameraCreationMode.free);
      await tester.runAsync(() async {
        final recorder = ui.PictureRecorder();
        DoodleRenderer(store).paintScene(
          Canvas(recorder),
          settings,
          draft.previewPlan(),
          1,
          showHand: false,
        );
        final picture = recorder.endRecording();
        final timedImage = await picture.toImage(320, 180);
        final timed = (await timedImage.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!;
        expect(timed.getUint8((90 * 320 + 160) * 4 + 1), greaterThan(200));
        timedImage.dispose();
        picture.dispose();
      });
      expect(scene.graphics.single, same(graphic));
      expect(scene.cameras.single, same(camera));
      expect(source.graphics.single.start, 10);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'frame handles resize continuously, move and scroll without committing',
    (tester) async {
      final store = ArtworkStore();
      addTearDown(store.dispose);
      const settings = ProjectSettings(showBrand: false);
      final scene = Scene();
      final source = await tester.runAsync(
        () => ScenePlan.build(scene, settings, store),
      );
      final draft = CameraDraftCubit(
        scene: scene,
        settings: settings,
        sourcePlan: source!,
        targets: [],
      );
      final clock = ValueNotifier<double>(0);
      addTearDown(draft.close);
      addTearDown(clock.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CameraCanvas(
              draft: draft,
              renderer: DoodleRenderer(store),
              clock: clock,
            ),
          ),
        ),
      );
      final frame = find.byKey(const ValueKey('camera-edit-frame'));
      final corner = find.byKey(const ValueKey('camera-frame-corner-3'));
      expect(corner.hitTestable(), findsOneWidget);
      final initial = tester.getRect(frame);
      final gesture = await tester.startGesture(tester.getCenter(corner));
      await gesture.moveBy(const Offset(-40, -25));
      await tester.pump();
      await gesture.moveBy(const Offset(-30, -20));
      await tester.pump();
      await gesture.up();
      final resized = tester.getRect(frame);
      expect(resized.topLeft.dx, closeTo(initial.topLeft.dx, .001));
      expect(resized.topLeft.dy, closeTo(initial.topLeft.dy, .001));
      expect(resized.width, lessThan(initial.width));
      final beforeMove = draft.state.move;
      await tester.drag(frame, const Offset(25, 15));
      await tester.pump();
      expect(draft.state.move.toX, greaterThan(beforeMove.toX));
      expect(draft.state.move.toY, greaterThan(beforeMove.toY));
      final zoom = draft.state.move.toZoom;
      await tester.sendEventToBinding(
        PointerScrollEvent(
          position: tester.getCenter(frame),
          scrollDelta: const Offset(0, -80),
        ),
      );
      await tester.pump();
      expect(draft.state.move.toZoom, greaterThan(zoom));
      expect(scene.cameras, isEmpty);
      expect(draft.state.error, isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets('oversized frames stay clipped to the camera workspace', (
    tester,
  ) async {
    final store = ArtworkStore();
    addTearDown(store.dispose);
    const settings = ProjectSettings(showBrand: false);
    final scene = Scene();
    final source = await tester.runAsync(
      () => ScenePlan.build(scene, settings, store),
    );
    final draft = CameraDraftCubit(
      scene: scene,
      settings: settings,
      sourcePlan: source!,
      targets: [],
    );
    final clock = ValueNotifier<double>(0);
    addTearDown(draft.close);
    addTearDown(clock.dispose);
    draft.frame(Offset(settings.size.width / 2, settings.size.height * 1.1), .5);
    const pixels = ValueKey('clipped-pixels');
    const workspace = ValueKey('bounded-workspace');
    await tester.pumpWidget(
      MaterialApp(
        home: RepaintBoundary(
          key: pixels,
          child: Scaffold(
            backgroundColor: Colors.black,
            body: Center(
              child: SizedBox(
                key: workspace,
                width: 340,
                height: 220,
                child: CameraCanvas(
                  draft: draft,
                  renderer: DoodleRenderer(store),
                  clock: clock,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final bounds = tester.getRect(find.byKey(workspace));
    final frame = tester.getRect(
      find.byKey(const ValueKey('camera-edit-frame')),
    );
    final point = Offset(bounds.left - 10, frame.top + 1);
    expect(point.dy, inInclusiveRange(bounds.top, bounds.bottom));
    await tester.runAsync(() async {
      final image = await tester
          .renderObject<RenderRepaintBoundary>(find.byKey(pixels))
          .toImage();
      final data = (await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!;
      final offset = (point.dy.floor() * image.width + point.dx.floor()) * 4;
      expect(
        [
          data.getUint8(offset),
          data.getUint8(offset + 1),
          data.getUint8(offset + 2),
        ],
        [0, 0, 0],
      );
      image.dispose();
    });
    await tester.pumpWidget(const SizedBox());
  });
}
