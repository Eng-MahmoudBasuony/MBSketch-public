import '../support/async_test_driver.dart';

import 'package:flutter/material.dart';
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
  testWidgets(
    'clock repaint keeps texture identity and independent widgets stable; source replacement disposes bridge',
    (tester) async {
      final player = Player(), store = ArtworkStore();
      final playback = VideoPlaybackCubit(player), ink = VideoInkCubit(store);
      final document = fixture.fixture();
      await tester.runAsync(() async {
        await ink.prepare(document);
        await playback.load(document.source);
      });
      var builds = 0;
      Widget screen() => MaterialApp(
        home: Builder(
          builder: (_) {
            builds++;
            return VideoInkViewport(
              playback: playback,
              ink: ink,
              renderer: VideoInkRenderer(DoodleRenderer(store)),
            );
          },
        ),
      );
      await tester.pumpWidget(screen());
      await tester.pump();
      final texture = tester.element(find.byType(Texture));
      final initialBuilds = builds;
      await playback.play();
      for (var i = 0; i < 60; i++) {
        player.bus.add(
          PresentedVideoFrame(
            serial: ++player.serial,
            presentationTime: Duration.zero,
            clockTime: Duration(microseconds: i * 100),
            width: 1920,
            height: 1080,
          ),
        );
        await tester.pump(const Duration(milliseconds: 8));
      }
      expect(tester.element(find.byType(Texture)), same(texture));
      expect(builds, initialBuilds);
      expect(identical(ink.state.plan!.document, document), isTrue);
      await tester.pumpWidget(const SizedBox());
      player.bus.add(
        PresentedVideoFrame(
          serial: ++player.serial,
          presentationTime: Duration.zero,
          clockTime: const Duration(milliseconds: 10),
          width: 1920,
          height: 1080,
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      await disposeWidgetFixture(tester, () async {
        await playback.close();
        await player.close();
        await ink.close();
        await store.dispose();
      });
    },
  );
}
