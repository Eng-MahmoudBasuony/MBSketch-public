import '../support/async_test_driver.dart';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/video_annotation/domain/sessions/video_playback_cubit.dart';
import 'package:mbsketch/features/video_annotation/presentation/widgets/video_transport.dart';

import 'video_document_test.dart' as fixture;
import 'video_playback_cubit_test.dart' as fake;

void main() {
  testWidgets('frame step uses source index, not an average frame rate', (
    tester,
  ) async {
    final player = fake.Player();
    final playback = VideoPlaybackCubit(player);
    await playback.load(fixture.source());
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(width: 700, child: VideoTransport(playback: playback)),
        ),
      ),
    );
    await tester.tap(find.byTooltip('Next video frame'));
    await tester.pump();
    expect(
      playback.state.frame!.presentationTime,
      fixture.source().frameTimes[1],
    );
    await tester.tap(find.byTooltip('Previous video frame'));
    await tester.pump();
    expect(playback.state.frame!.presentationTime, Duration.zero);
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
    await disposeWidgetFixture(tester, () async {
      await playback.close();
      await player.close();
    });
  });
  for (final direction in TextDirection.values) {
    testWidgets('scrub commits one seek on release in $direction', (
      tester,
    ) async {
      final player = fake.Player();
      final playback = VideoPlaybackCubit(player);
      await playback.load(fixture.source());
      var seeks = 0;
      player.seeking = (time) async {
        seeks++;
        return player.frame(time.microseconds);
      };
      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: direction,
            child: Scaffold(
              body: SizedBox(
                width: 700,
                child: VideoTransport(playback: playback),
              ),
            ),
          ),
        ),
      );
      final slider = find.byWidgetPredicate(
        (widget) =>
            widget is Semantics && widget.properties.label == 'Video position',
      );
      final start = tester.getTopLeft(slider) + const Offset(30, 20);
      final gesture = await tester.startGesture(start);
      await gesture.moveBy(const Offset(60, 0));
      await tester.pump();
      await gesture.moveBy(const Offset(80, 0));
      await tester.pump();
      expect(seeks, 0);
      await gesture.up();
      await tester.pump();
      expect(seeks, 1);
      expect(
        playback.state.frame!.presentationTime,
        fixture.source().frameAt(playback.state.position),
      );
      final cancelled = await tester.startGesture(start);
      await cancelled.moveBy(const Offset(100, 0));
      await tester.pump();
      await cancelled.cancel();
      await tester.pump();
      expect(seeks, 1);
      await tester.pumpWidget(const SizedBox());
      await disposeWidgetFixture(tester, () async {
        await playback.close();
        await player.close();
      });
      expect(tester.takeException(), isNull);
    });
  }
}
