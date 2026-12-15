import '../support/async_test_driver.dart';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/drawing/presentation/drawing_canvas/drawing_surface.dart';
import 'package:mbsketch/features/video_annotation/domain/video_target_draft.dart';
import 'package:mbsketch/features/video_annotation/presentation/workspace/video_workspace_session.dart';
import 'package:mbsketch/features/video_annotation/presentation/target_selection/video_target_selection_dialog.dart';

import 'video_ink_plan_test.dart' as fixture;
import 'video_playback_cubit_test.dart' as fake;
import 'video_workspace_session_test.dart' show SilentMixer;

void main() {
  for (final direction in TextDirection.values) {
    testWidgets(
      'target selection $direction uses fitted source pixels without committing and rejects seek interruption',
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
        VideoTargetDraft? result;
        await tester.pumpWidget(
          MaterialApp(
            home: Directionality(
              textDirection: direction,
              child: Builder(
                builder: (context) => TextButton(
                  onPressed: () async {
                    result = await showVideoTargetSelectionDialog(
                      context,
                      session: session,
                    );
                  },
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        final surface = find.byType(DrawingSurface);
        final size = tester.getSize(surface);
        final origin = tester.getTopLeft(surface);
        final fit = size.width / session.document.state.document.source.width;
        final gesture = await tester.startGesture(
          origin + const Offset(100, 200) * fit,
        );
        await gesture.moveTo(origin + const Offset(400, 240) * fit);
        await gesture.up();
        await tester.pump();
        expect(session.document.state.revision, 0);
        await tester.runAsync(
          () => session.media.playback.seekTo(fixture.ms(40)),
        );
        await tester.pump();
        expect(
          tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
          isNull,
        );
        await tester.runAsync(
          () => session.media.playback.seekTo(Duration.zero),
        );
        await tester.pump();
        await tester.tap(find.text('Review tracking'));
        await tester.pumpAndSettle();
        expect(result, isNotNull);
        expect(result!.target.region.x, closeTo(100, 1));
        expect(result!.target.region.y, closeTo(200, 1));
        expect(result!.target.region.width, closeTo(300, 2));
        expect(result!.target.region.height, closeTo(40, 2));
        expect(result!.target.viewport.toCoordinates(), [0, 0, 1920, 1080]);
        expect(session.document.state.revision, 0);
        await tester.pumpWidget(const SizedBox());
        await disposeWidgetFixture(tester, session.close);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
