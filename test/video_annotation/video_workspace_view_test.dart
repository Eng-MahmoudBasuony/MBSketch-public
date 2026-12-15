import '../support/async_test_driver.dart';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/video_annotation/presentation/workspace/video_workspace_session.dart';
import 'package:mbsketch/features/video_annotation/domain/contracts/video_playback.dart';
import 'package:mbsketch/features/video_annotation/presentation/workspace/video_workspace_view.dart';
import 'package:mbsketch/features/drawing/domain/drawing_stroke.dart';

import 'video_ink_plan_test.dart' as fixture;
import 'video_playback_cubit_test.dart' as fake;
import 'video_workspace_session_test.dart' show SilentMixer;

void main() {
  for (final direction in TextDirection.values) {
    testWidgets(
      'saved target review dispatches identity without document mutation in $direction',
      (tester) async {
        final player = fake.Player();
        late VideoWorkspaceSession session;
        await tester.runAsync(() async {
          session = VideoWorkspaceSession(
            document: fixture.fixture(),
            player: player,
            mixer: SilentMixer(),
          );
          await session.ready;
        });
        String? reviewed;
        await tester.pumpWidget(
          MaterialApp(
            home: Directionality(
              textDirection: direction,
              child: Scaffold(
                body: VideoWorkspaceView(
                  session: session,
                  drawDuration: fixture.ms(500),
                  annotationName: 'mark',
                  onReviewTarget: (id) => reviewed = id,
                ),
              ),
            ),
          ),
        );
        final before = session.document.state.document;
        await tester.tap(find.byTooltip('Review saved tracking'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Tracking target 1'));
        await tester.pumpAndSettle();
        expect(reviewed, before.targets.single.id);
        expect(session.document.state.document, same(before));
        expect(session.document.state.revision, 0);
        await session.media.playback.play();
        await tester.pump();
        await tester.tap(find.byTooltip('Review saved tracking'));
        await tester.pump();
        expect(find.text('Tracking target 1'), findsNothing);
        expect(session.document.state.revision, 0);
        await tester.pumpWidget(const SizedBox());
        await disposeWidgetFixture(tester, session.close);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'workspace keeps document controls stable during playback in $direction',
      (tester) async {
        final player = fake.Player();
        late final VideoWorkspaceSession session;
        await tester.runAsync(() async {
          session = VideoWorkspaceSession(
            document: fixture.fixture(),
            player: player,
            mixer: SilentMixer(),
          );
          await session.ready;
        });
        var inspections = 0;
        await tester.pumpWidget(
          MaterialApp(
            home: Directionality(
              textDirection: direction,
              child: Scaffold(
                body: VideoWorkspaceView(
                  session: session,
                  drawDuration: fixture.ms(500),
                  annotationName: 'mark',
                  onInspect: (_) => inspections++,
                ),
              ),
            ),
          ),
        );
        final originalViewport = tester.getRect(find.byType(Texture));
        for (final tool in [
          DrawingTool.line,
          DrawingTool.freehand,
          DrawingTool.rectangle,
          DrawingTool.select,
        ]) {
          session.drawing.choose(tool);
          await tester.pump();
          expect(
            tester.getRect(find.byType(Texture)),
            originalViewport,
            reason: 'changing drawing controls must not move the source image',
          );
        }
        final list = tester.element(find.byType(ListTile));
        final texture = tester.element(find.byType(Texture));
        await tester.tap(find.byType(ListTile));
        expect(inspections, 1);
        await session.media.playback.play();
        for (var tick = 0; tick < 20; tick++) {
          player.bus.add(
            PresentedVideoFrame(
              serial: ++player.serial,
              presentationTime: Duration.zero,
              clockTime: Duration(milliseconds: tick * 8),
              width: 1920,
              height: 1080,
            ),
          );
          await tester.pump(const Duration(milliseconds: 8));
        }
        expect(tester.element(find.byType(ListTile)), same(list));
        expect(tester.element(find.byType(Texture)), same(texture));
        expect(session.document.state.revision, 0);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        await disposeWidgetFixture(tester, session.close);
      },
    );
  }
  testWidgets(
    'native-sized pointer layer commits one move and retains texture',
    (tester) async {
      late VideoWorkspaceSession session;
      await tester.runAsync(() async {
        session = VideoWorkspaceSession(
          document: fixture.fixture(),
          player: fake.Player(),
          mixer: SilentMixer(),
        );
        await session.ready;
        await session.media.playback.seekTo(fixture.ms(40));
      });
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: VideoWorkspaceView(
              session: session,
              drawDuration: fixture.ms(500),
              annotationName: 'mark',
            ),
          ),
        ),
      );
      final original = session.document.state.document;
      final texture = tester.element(find.byType(Texture));
      final bounds = tester.getRect(find.byType(Texture));
      final fit = bounds.width / original.source.width;
      final start = bounds.topLeft + Offset(200 * fit, 250 * fit);
      final gesture = await tester.startGesture(start);
      await gesture.moveBy(const Offset(30, 15));
      await tester.pump();
      expect(session.document.state.document, same(original));
      expect(session.ink.state.plan!.document, same(original));
      expect(tester.element(find.byType(Texture)), same(texture));
      await gesture.up();
      await tester.pump();
      expect(session.document.state.revision, 1);
      final graphic =
          session.document.state.document.annotations.single.graphic;
      expect(graphic.x, closeTo(100 + 30 / fit / 1.2, .0001));
      expect(graphic.y, closeTo(200 + 15 / fit / 1.2, .0001));
      session.document.undo();
      expect(session.document.state.document, same(original));
      await tester.pumpWidget(const SizedBox());
      await disposeWidgetFixture(tester, session.close);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'annotation menu deletes once and Undo restores the same artwork and tracking',
    (tester) async {
      late VideoWorkspaceSession session;
      await tester.runAsync(() async {
        session = VideoWorkspaceSession(
          document: fixture.fixture(),
          player: fake.Player(),
          mixer: SilentMixer(),
        );
        await session.ready;
      });
      final original = session.document.state.document;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: VideoWorkspaceView(
              session: session,
              drawDuration: fixture.ms(500),
              annotationName: 'mark',
            ),
          ),
        ),
      );
      await tester.tap(find.byTooltip('Annotation properties'));
      await tester.pumpAndSettle();
      expect(find.text('Annotation timing'), findsOneWidget);
      expect(find.text('Annotation position and size'), findsOneWidget);
      await tester.tap(find.text('Delete annotation'));
      await tester.pumpAndSettle();
      expect(session.document.state.document.annotations, isEmpty);
      expect(session.document.state.document.targets, same(original.targets));
      expect(session.document.state.revision, 1);
      session.document.undo();
      await tester.pumpAndSettle();
      expect(session.document.state.document, same(original));
      expect(find.byType(ListTile), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await disposeWidgetFixture(tester, session.close);
      expect(tester.takeException(), isNull);
    },
  );
}
