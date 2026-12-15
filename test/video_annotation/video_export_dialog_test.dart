import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/video_annotation/presentation/export/video_export_cubit.dart';
import 'package:mbsketch/features/video_annotation/domain/export/video_export_work.dart';
import 'package:mbsketch/features/video_annotation/presentation/export/video_export_dialog.dart';

import 'video_export_cubit_test.dart' as fake;
import 'video_ink_plan_test.dart' as fixture;

void main() {
  for (final direction in TextDirection.values) {
    testWidgets(
      'export dialog $direction retains busy route, cancels and releases staging',
      (tester) async {
        final render = fake.Render(),
            publisher = fake.Publisher(),
            output = fake.Output();
        final owner = VideoExportCubit(
          createExport: (_, _) => render,
          publisher: publisher,
        );
        addTearDown(owner.close);
        await tester.pumpWidget(
          MaterialApp(
            home: Directionality(
              textDirection: direction,
              child: Builder(
                builder: (context) => TextButton(
                  onPressed: () => showVideoExportDialog(
                    context,
                    owner: owner,
                    snapshot: fixture.fixture(),
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Export MP4'), findsOneWidget);
        expect(
          tester.widget<PopScope<void>>(find.byType(PopScope<void>)).canPop,
          isFalse,
        );
        await tester.tap(find.text('Cancel'));
        await tester.pump();
        expect(find.text('Cancelling export…'), findsOneWidget);
        expect(
          tester
              .widget<TextButton>(find.widgetWithText(TextButton, 'Cancel'))
              .onPressed,
          isNull,
        );
        render.completion.complete(output);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Export cancelled.'), findsOneWidget);
        expect(output.closes, 1);
        expect(publisher.calls, 0);
        await tester.tap(find.text('Close'));
        await tester.pumpAndSettle();
        expect(find.byType(VideoExportDialog), findsNothing);
        expect(owner.isClosed, isFalse);
      },
    );
  }

  testWidgets(
    'committed path remains visible after publication teardown failure',
    (tester) async {
      final render = fake.Render(),
          publisher = fake.Publisher(),
          output = fake.Output();
      final owner = VideoExportCubit(
        createExport: (_, _) => render,
        publisher: publisher,
      );
      addTearDown(owner.close);
      final work = owner.start(fixture.fixture(), 'video.mp4');
      await tester.pumpWidget(
        MaterialApp(home: VideoExportDialog(owner: owner)),
      );
      render.completion.complete(output);
      await tester.pump();
      publisher.publication.completion.completeError(
        VideoExportPublicationFailure(
          StateError('Cleanup failed'),
          committedPath: '/selected/video.mp4',
        ),
      );
      await tester.pump();
      await work;
      await tester.pump();
      expect(
        find.text(
          'The video was saved, but temporary resources could not be released.',
        ),
        findsOneWidget,
      );
      expect(find.text('/selected/video.mp4'), findsOneWidget);
      expect(output.closes, 1);
      expect(tester.takeException(), isNull);
    },
  );
}
