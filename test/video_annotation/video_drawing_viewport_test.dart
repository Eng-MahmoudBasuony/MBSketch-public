import '../support/async_test_driver.dart';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/drawing/domain/drawing_stroke.dart';
import 'package:mbsketch/features/drawing/presentation/drawing_canvas/drawing_surface.dart';
import 'package:mbsketch/features/video_annotation/presentation/workspace/video_workspace_session.dart';
import 'package:mbsketch/features/video_annotation/presentation/workspace/widgets/video_drawing_viewport.dart';

import 'video_ink_plan_test.dart' as fixture;
import 'video_playback_cubit_test.dart' as fake;
import 'video_workspace_session_test.dart' show SilentMixer;

void main() {
  testWidgets(
    'shared drawing surface maps fitted video pixels and cancels seek-interrupted strokes',
    (tester) async {
      final original = fixture.fixture();
      late final VideoWorkspaceSession session;
      await tester.runAsync(() async {
        session = VideoWorkspaceSession(
          document: original,
          player: fake.Player(),
          mixer: SilentMixer(),
        );
        await session.ready;
      });
      session.editing.selectTarget('target');
      session.drawing.choose(DrawingTool.ellipse);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 480,
                child: VideoDrawingViewport(
                  session: session,
                  drawDuration: fixture.ms(500),
                  annotationName: 'ellipse',
                ),
              ),
            ),
          ),
        ),
      );
      final surface = find.byType(DrawingSurface);
      final origin = tester.getTopLeft(surface);
      final gesture = await tester.startGesture(origin + const Offset(50, 60));
      await gesture.moveBy(const Offset(50, 20));
      await tester.pump();
      // Pointer motion is a draft and must not enter document or audio preparation.
      expect(session.document.state.document, same(original));
      await gesture.up();
      await tester.pump();
      final annotation = session.document.state.document.annotations.last;
      expect(annotation.targetId, 'target');
      expect(annotation.graphic.rect.center.dx, closeTo(300, 1));
      expect(annotation.graphic.rect.center.dy, closeTo(280, 1));
      expect(annotation.timing.start, Duration.zero);
      expect(session.document.state.revision, 1);
      session.document.undo();
      await tester.pump();
      expect(session.document.state.document, same(original));
      final interrupted = await tester.startGesture(
        origin + const Offset(50, 60),
      );
      await interrupted.moveBy(const Offset(40, 10));
      await tester.pump();
      await tester.runAsync(
        () => session.media.playback.seekTo(fixture.ms(40)),
      );
      await tester.pump();
      await interrupted.up();
      await tester.pump();
      expect(session.document.state.document, same(original));
      expect(session.drawing.state.points, isEmpty);
      await tester.pumpWidget(const SizedBox());
      await disposeWidgetFixture(tester, session.close);
      expect(tester.takeException(), isNull);
    },
  );
}
