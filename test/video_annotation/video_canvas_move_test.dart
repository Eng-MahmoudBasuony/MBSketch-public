import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/video_annotation/presentation/workspace/video_canvas_move_cubit.dart';
import 'package:mbsketch/features/video_annotation/domain/sessions/video_document_cubit.dart';
import 'package:mbsketch/features/video_annotation/presentation/workspace/video_ink_cubit.dart';
import 'package:mbsketch/features/video_annotation/domain/sessions/video_playback_cubit.dart';
import 'package:mbsketch/features/video_annotation/domain/video_annotation_document.dart';

import 'video_ink_plan_test.dart' as fixture;
import 'video_playback_cubit_test.dart' as fake;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Future<
    (
      VideoDocumentCubit,
      VideoPlaybackCubit,
      VideoInkCubit,
      VideoCanvasMoveCubit,
    )
  >
  setup(VideoAnnotationDocument source) async {
    final document = VideoDocumentCubit(source), player = fake.Player();
    final playback = VideoPlaybackCubit(player), store = ArtworkStore();
    final ink = VideoInkCubit(store);
    await playback.load(source.source);
    await playback.seekTo(fixture.ms(40));
    await ink.prepare(source);
    final moving = VideoCanvasMoveCubit(
      document: document,
      playback: playback,
      ink: ink,
    );
    addTearDown(() async {
      await moving.close();
      await ink.close();
      await playback.close();
      await player.close();
      store.dispose();
      await document.close();
    });
    return (document, playback, ink, moving);
  }

  test(
    'tracked drag reuses prepared ink and commits once; Undo retains metadata',
    () async {
      final original = fixture.fixture();
      final (document, playback, ink, moving) = await setup(original);
      final prepared = ink.state.plan;
      expect(moving.begin(const Offset(200, 250)), isTrue);
      for (var i = 1; i <= 100; i++) {
        moving.move(Offset(200 + i * 1.2, 250 - i * .6));
        expect(document.state.revision, 0);
        expect(ink.state.plan, same(prepared));
      }
      expect(moving.state.offset.dx, closeTo(100, .00001));
      expect(moving.state.offset.dy, closeTo(-50, .00001));
      expect(moving.finish(), isTrue);
      expect(document.state.revision, 1);
      expect(moving.state.awaitingPreparation, isTrue);
      expect(moving.state.plan, same(prepared));
      final changed = document.state.document.annotations.single;
      expect(changed.graphic.x, closeTo(200, .00001));
      expect(changed.graphic.y, closeTo(150, .00001));
      expect(changed.timing, same(original.annotations.single.timing));
      expect(changed.targetId, original.annotations.single.targetId);
      expect(changed.graphic.svg, original.annotations.single.graphic.svg);
      await ink.prepare(document.state.document);
      await Future<void>.delayed(Duration.zero);
      expect(moving.state.plan, isNull);
      document.undo();
      expect(document.state.document, same(original));
      document.redo();
      expect(document.state.document.annotations.single, same(changed));
      expect(playback.isClosed, isFalse);
    },
  );

  test(
    'cancel/no-op/stale frame and intervening document cannot commit',
    () async {
      final original = fixture.fixture();
      final (document, playback, ink, moving) = await setup(original);
      expect(moving.begin(const Offset(200, 250)), isTrue);
      final stationary = moving.state;
      moving.move(const Offset(200, 250));
      expect(moving.state, same(stationary));
      expect(moving.finish(), isFalse);
      expect(document.state.canUndo, isFalse);
      expect(moving.begin(const Offset(200, 250)), isTrue);
      moving.move(const Offset(260, 250));
      final translated = moving.state;
      moving.move(const Offset(260, 250));
      expect(moving.state, same(translated));
      moving.cancel();
      expect(document.state.document, same(original));
      expect(moving.begin(const Offset(200, 250)), isTrue);
      moving.move(const Offset(260, 250));
      document.commit(original.copyWith(title: 'intervening'));
      expect(moving.finish(), isFalse);
      expect(document.state.document.title, 'intervening');
      await ink.prepare(document.state.document);
      await Future<void>.delayed(Duration.zero);
      expect(moving.begin(const Offset(200, 250)), isTrue);
      moving.move(const Offset(260, 250));
      await playback.seekTo(fixture.ms(90));
      expect(moving.finish(), isFalse);
      expect(
        document.state.document.annotations.single,
        same(original.annotations.single),
      );
      expect(
        moving.begin(const Offset(200, 250)),
        isFalse,
        reason: 'lost tracking cannot capture a pointer',
      );
    },
  );

  test(
    'reverse compositing, rotated bounds, hidden and locked policy',
    () async {
      final original = fixture.fixture(), mark = original.annotations.single;
      VideoAnnotation item(
        String id, {
        bool locked = false,
        bool visible = true,
      }) => VideoAnnotation(
        graphic: mark.graphic.copyWith(
          id: id,
          locked: locked,
          visible: visible,
          rotation: math.pi / 2,
        ),
        timing: mark.timing,
      );
      final document = original.copyWith(
        annotations: [
          item('back'),
          item('front'),
          item('locked', locked: true),
          item('hidden', visible: false),
        ],
      );
      final (_, playback, _, moving) = await setup(document);
      expect(moving.begin(const Offset(250, 300)), isTrue);
      expect(moving.state.ink!.annotation.id, 'front');
      moving.cancel();
      expect(
        moving.begin(const Offset(110, 220)),
        isFalse,
        reason: 'unrotated rectangle does not represent the painted bounds',
      );
      await playback.seekTo(fixture.ms(950));
      expect(
        moving.begin(const Offset(250, 300)),
        isFalse,
        reason: 'geometry gestures do not race playback exit animations',
      );
    },
  );
}
