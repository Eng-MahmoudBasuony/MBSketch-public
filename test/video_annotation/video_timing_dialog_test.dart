import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/l10n/app_strings.dart';
import 'package:mbsketch/features/video_annotation/domain/sessions/video_document_cubit.dart';
import 'package:mbsketch/features/video_annotation/domain/annotation_timing.dart';
import 'package:mbsketch/features/video_annotation/presentation/timing_editor/video_timing_dialog.dart';
import 'package:mbsketch/features/design_system/presentation/fields/numeric_field.dart';

import 'video_document_test.dart' as fixture;

void main() {
  test('seconds conversion rejects invalid and zero-rounded draw spans', () {
    for (final value in [null, double.nan, double.infinity, -1.0, 1e20]) {
      expect(AnnotationTiming.durationFromSeconds(value), isNull);
    }
    expect(
      AnnotationTiming.durationFromSeconds(.0000001, positive: true),
      isNull,
    );
    expect(AnnotationTiming.durationFromSeconds(0), Duration.zero);
    expect(AnnotationTiming.durationFromSeconds(.041), fixture.us(41000));
  });
  testWidgets(
    'hiding invalid Arabic exit timing restores Apply without committing',
    (tester) async {
      final owner = VideoDocumentCubit(fixture.document());
      addTearDown(owner.close);
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ar'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => showVideoTimingDialog(
                context,
                owner: owner,
                annotation: owner.state.document.annotations.single,
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      final exit = find.byWidgetPredicate(
        (w) =>
            w is NumericField &&
            w.label == lookupAppLocalizations(const Locale('ar')).exitDurationS,
      );
      await tester.enterText(
        find.descendant(of: exit, matching: find.byType(TextField)),
        '-1',
      );
      await tester.pumpAndSettle();
      FilledButton apply() =>
          tester.widget<FilledButton>(find.byType(FilledButton));
      expect(apply().onPressed, isNull);
      await tester.ensureVisible(find.byType(Switch));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(exit, findsNothing);
      expect(apply().onPressed, isNotNull);
      expect(owner.state.revision, 0);
    },
  );

  for (final direction in TextDirection.values) {
    testWidgets(
      'timing dialog $direction validates buffers, cancels and commits one Undo',
      (tester) async {
        final owner = VideoDocumentCubit(fixture.document());
        addTearDown(owner.close);
        await tester.pumpWidget(
          MaterialApp(
            home: Directionality(
              textDirection: direction,
              child: Builder(
                builder: (context) => TextButton(
                  onPressed: () => showVideoTimingDialog(
                    context,
                    owner: owner,
                    annotation: owner.state.document.annotations.single,
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        );
        Future<void> open() async {
          await tester.tap(find.text('open'));
          await tester.pumpAndSettle();
        }

        Finder input(String label) => find.descendant(
          of: find.byWidgetPredicate(
            (widget) => widget is NumericField && widget.label == label,
          ),
          matching: find.byType(TextField),
        );
        await open();
        await tester.enterText(input('Drawing duration (s)'), '0');
        await tester.pump();
        expect(
          tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
          isNull,
        );
        expect(owner.state.revision, 0);
        await tester.enterText(input('Drawing duration (s)'), '0.03');
        await tester.pump();
        expect(
          tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
          isNotNull,
        );
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(owner.state.revision, 0);
        await open();
        await tester.enterText(input('Drawing duration (s)'), '0.03');
        await tester.tap(find.byType(Switch));
        await tester.pumpAndSettle();
        expect(input('Keep visible after drawing (s)'), findsOneWidget);
        await tester.enterText(input('Keep visible after drawing (s)'), '0.01');
        await tester.tap(find.text('Apply'));
        await tester.pumpAndSettle();
        expect(owner.state.revision, 1);
        expect(
          owner.state.document.annotations.single.timing.drawDuration,
          fixture.us(30000),
        );
        expect(
          owner.state.document.annotations.single.timing.hold,
          fixture.us(10000),
        );
        owner.undo();
        expect(owner.state.document.annotations.single.timing.hold, isNull);
        expect(
          owner.state.document.annotations.single.timing.drawDuration,
          fixture.us(13000),
        );
      },
    );
  }
}
