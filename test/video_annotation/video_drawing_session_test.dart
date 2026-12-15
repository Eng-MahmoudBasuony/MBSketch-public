import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/drawing/domain/sessions/drawing_cubit.dart';
import 'package:mbsketch/features/drawing/domain/drawing_stroke.dart';
import 'package:mbsketch/features/video_annotation/domain/sessions/video_document_cubit.dart';
import 'package:mbsketch/features/video_annotation/domain/video_drawing_session.dart';
import 'package:mbsketch/features/video_annotation/domain/sessions/video_playback_cubit.dart';
import 'package:mbsketch/features/video_annotation/domain/contracts/video_playback.dart';

import 'video_ink_plan_test.dart' as fixture;
import 'video_playback_cubit_test.dart' as fake;

void main() {
  test(
    'held VFR image anchors geometry at PTS but drawing at paused clock',
    () async {
      final original = fixture.fixture();
      final document = VideoDocumentCubit(original);
      final player = fake.Player();
      final playback = VideoPlaybackCubit(player);
      final drawing = DrawingCubit();
      final editing = VideoDrawingSession(
        document: document,
        playback: playback,
        drawing: drawing,
      );
      addTearDown(() async {
        await editing.close();
        await drawing.close();
        await playback.close();
        await player.close();
        await document.close();
      });
      await playback.load(original.source);
      editing.selectTarget('target');
      await playback.play();
      await Future<void>.delayed(Duration.zero);
      final playingScope = editing.state.scope;
      for (final clock in [10, 20, 30]) {
        player.bus.add(
          PresentedVideoFrame(
            serial: ++player.serial,
            presentationTime: Duration.zero,
            clockTime: fixture.ms(clock),
            width: original.source.width,
            height: original.source.height,
          ),
        );
        await Future<void>.delayed(Duration.zero);
        expect(
          editing.state.scope,
          playingScope,
          reason: 'held-image playing ticks must not rebuild gesture drafts',
        );
      }
      await playback.pause();
      await Future<void>.delayed(Duration.zero);
      expect(editing.state.anchor!.frame, Duration.zero);
      expect(editing.state.startTime, fixture.ms(30));
      final stroke = DrawingStroke(
        tool: DrawingTool.singleUnderline,
        style: const DrawingStyle(),
        points: [const Offset(100, 220), const Offset(200, 220)],
      );
      expect(
        editing.complete(
          scope: editing.state.scope,
          stroke: stroke,
          drawDuration: fixture.ms(500),
          name: 'VFR mark',
        ),
        isTrue,
      );
      final annotation = document.state.document.annotations.last;
      expect(annotation.targetId, 'target');
      expect(annotation.timing.start, fixture.ms(30));
      expect(annotation.timing.revealAt(fixture.ms(30)), 0);
      expect(annotation.timing.revealAt(fixture.ms(280)), .5);
      expect(annotation.timing.revealAt(fixture.ms(530)), 1);
      expect(document.state.revision, 1);
      document.undo();
      expect(document.state.document, same(original));
      await Future<void>.delayed(Duration.zero);
      final staleScope = editing.state.scope;
      player.seeking = (_) async => PresentedVideoFrame(
        serial: ++player.serial,
        presentationTime: Duration.zero,
        clockTime: fixture.ms(35),
        width: original.source.width,
        height: original.source.height,
      );
      await playback.seekTo(Duration.zero);
      expect(
        editing.complete(
          scope: staleScope,
          stroke: stroke,
          drawDuration: fixture.ms(500),
          name: 'stale clock',
        ),
        isFalse,
      );
      expect(document.state.document, same(original));
    },
  );

  test('paused drawing commits once; seeks, edits and target loss reject old gestures', () async {
    final original = fixture.fixture();
    final document = VideoDocumentCubit(original);
    final player = fake.Player();
    final playback = VideoPlaybackCubit(player);
    final drawing = DrawingCubit();
    final editing = VideoDrawingSession(
      document: document,
      playback: playback,
      drawing: drawing,
    );
    addTearDown(() async {
      await editing.close();
      await drawing.close();
      await playback.close();
      await player.close();
      await document.close();
    });
    await playback.load(original.source);
    editing.selectTarget('target');
    drawing.choose(DrawingTool.singleUnderline);
    final scope = editing.state.scope;
    drawing.begin(const Offset(100, 220), 'draft');
    drawing.append(const Offset(200, 220));
    final stroke = DrawingStroke(
      tool: DrawingTool.singleUnderline,
      style: const DrawingStyle(),
      points: [const Offset(100, 220), const Offset(200, 220)],
    );
    expect(
      editing.complete(
        scope: scope,
        stroke: stroke,
        drawDuration: fixture.ms(500),
        name: 'mark',
      ),
      isTrue,
    );
    expect(document.state.revision, 1);
    expect(document.state.document.annotations.last.targetId, 'target');
    expect(drawing.state.points, isEmpty);
    expect(
      editing.complete(
        scope: scope,
        stroke: stroke,
        drawDuration: fixture.ms(500),
        name: 'stale',
      ),
      isFalse,
    );
    document.undo();
    expect(document.state.document, same(original));
    final beforeSeek = editing.state.scope;
    await playback.seekTo(fixture.ms(40));
    await Future<void>.delayed(Duration.zero);
    expect(editing.state.anchor!.frame, fixture.ms(40));
    expect(
      editing.complete(
        scope: beforeSeek,
        stroke: stroke,
        drawDuration: fixture.ms(500),
        name: 'stale',
      ),
      isFalse,
    );
    await playback.seekTo(fixture.ms(90));
    await Future<void>.delayed(Duration.zero);
    expect(editing.state.anchor, isNull);
    expect(editing.state.error, isNotNull);
    editing.selectTarget(null);
    expect(editing.state.anchor, isNotNull);
    await playback.play();
    await Future<void>.delayed(Duration.zero);
    expect(editing.state.anchor, isNull);
    final playingScope = editing.state.scope;
    player.bus.add(player.frame(40));
    player.bus.add(player.frame(90));
    expect(editing.state.scope, playingScope);
    expect(document.state.document, same(original));
  });
}
