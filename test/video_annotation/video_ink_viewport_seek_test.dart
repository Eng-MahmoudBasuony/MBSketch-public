import '../support/async_test_driver.dart';

import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/features/video_annotation/presentation/workspace/video_ink_cubit.dart';
import 'package:mbsketch/features/video_annotation/domain/video_ink_renderer.dart';
import 'package:mbsketch/features/video_annotation/domain/contracts/video_playback.dart';
import 'package:mbsketch/features/video_annotation/domain/sessions/video_playback_cubit.dart';
import 'package:mbsketch/features/video_annotation/presentation/widgets/video_ink_viewport.dart';

import 'video_ink_plan_test.dart' as fixture;
import 'video_playback_cubit_test.dart' show Player;

void main() {
  testWidgets('paused seeks repaint ink with the displayed source transform', (
    tester,
  ) async {
    final player = Player(), store = ArtworkStore();
    final playback = VideoPlaybackCubit(player), ink = VideoInkCubit(store);
    final source = fixture.fixture().source;
    await tester.runAsync(() async {
      await ink.prepare(fixture.fixture().copyWith(source: source));
      await playback.load(source);
    });
    final key = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        home: RepaintBoundary(
          key: key,
          child: VideoInkViewport(
            playback: playback,
            ink: ink,
            renderer: VideoInkRenderer(DoodleRenderer(store)),
          ),
        ),
      ),
    );
    await tester.pump();
    final captures = <List<int>>[];
    for (final time in [0, 40000]) {
      player.seeking = (_) async => PresentedVideoFrame(
        serial: ++player.serial,
        presentationTime: Duration(microseconds: time),
        clockTime: const Duration(seconds: 1),
        width: 1920,
        height: 1080,
      );
      await playback.seekTo(Duration(microseconds: time));
      await tester.pump();
      await tester.runAsync(() async {
        final image =
            await (key.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary)
                .toImage();
        try {
          captures.add(
            (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer
                .asUint8List()
                .toList(),
          );
        } finally {
          image.dispose();
        }
      });
    }
    expect(captures[0], isNot(equals(captures[1])));
    await tester.pumpWidget(const SizedBox());
    await disposeWidgetFixture(tester, () async {
      await playback.close();
      await player.close();
      await ink.close();
      await store.dispose();
    });
  });
}
