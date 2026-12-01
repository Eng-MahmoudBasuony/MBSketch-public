import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/graphic_transform.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/features/drawing/domain/drawing_geometry.dart';
import 'package:mbsketch/features/drawing/domain/drawing_stroke.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('resized rotated doodles preserve ink, persistence and intermediate export parity', () async {
    final store = ArtworkStore();
    try {
      for (final tool in DrawingTool.values.where((t) => t.isPreset)) {
        final original = DrawingGeometry.graphic(
          DrawingStroke(
            tool: tool,
            style: const DrawingStyle(color: 0xff8647c9, width: 6),
            points: const [Offset(160, 160), Offset(640, 300)],
          ),
          name: tool.name,
        );
        final resized = resizeGraphicFromHandle(
          original.copyWith(rotation: .2),
          ResizeHandle.left,
          const Offset(-70, 0),
        );
        final saved = Graphic.fromJson(resized.toJson());
        expect(saved.svg, original.svg);
        expect(saved.id, original.id);
        final plan = await ProjectPlan.build(
          DoodleProject(
            scenes: [
              Scene(graphics: [saved]),
            ],
          ),
          store,
        );
        final renderer = DoodleRenderer(store);
        for (final time in [.2, .55, 1.0]) {
          final recorder = PictureRecorder();
          renderer.paintProject(
            Canvas(recorder),
            const Size(480, 270),
            plan,
            time,
            hideHand: true,
          );
          final picture = recorder.endRecording();
          final preview = await picture.toImage(480, 270);
          picture.dispose();
          final exported = await renderer.frame(
            plan,
            time,
            hideHand: true,
            scale: .5,
          );
          try {
            expect(
              (await preview.toByteData())!.buffer.asUint8List(),
              (await exported.toByteData())!.buffer.asUint8List(),
              reason: '${tool.name}: $time',
            );
          } finally {
            preview.dispose();
            exported.dispose();
          }
        }
        if (tool == DrawingTool.curvedArrow &&
            Platform.environment['MBSKETCH_HANDLE_REVIEW'] != null) {
          final recorder = PictureRecorder();
          ScenePainter(
            renderer: renderer,
            plan: plan,
            time: 0,
            editorScene: 0,
            selection: {saved.id},
          ).paint(Canvas(recorder), const Size(960, 540));
          final picture = recorder.endRecording();
          final image = await picture.toImage(960, 540);
          picture.dispose();
          try {
            final file = File(
              '${Platform.environment['MBSKETCH_HANDLE_REVIEW']}/handles.png',
            );
            await file.parent.create(recursive: true);
            await file.writeAsBytes(
              (await image.toByteData(format: ImageByteFormat.png))!.buffer
                  .asUint8List(),
            );
          } finally {
            image.dispose();
          }
        }
      }
    } finally {
      store.dispose();
    }
  });
}
