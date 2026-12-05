import 'support/async_test_driver.dart';

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/video_director/presentation/director/director_cubit.dart';
import 'package:mbsketch/features/video_director/application/use_cases/director_spend_operation.dart';
import 'package:mbsketch/features/video_director/domain/director_spend.dart';
import 'package:mbsketch/features/video_director/domain/director_spend_estimate.dart';
import 'package:mbsketch/features/video_director/data/director_spend_io.dart';
import 'package:mbsketch/features/video_director/presentation/director/widgets/director_spend_panel.dart';

import 'script_studio_test.dart' show FakeStudioAi;
import 'video_director_cubit_test.dart' show Sessions, Tools;

void main() {
  testWidgets(
    'request limits and new operation require explicit idle intent and retain history',
    (tester) async {
      late Directory directory;
      late DirectorSpendOperation operation;
      late FakeStudioAi ai;
      late DirectorCubit director;
      await tester.runAsync(() async {
        directory = await Directory.systemTemp.createTemp('spend-panel-');
        operation = DirectorSpendOperation(
          FileDirectorSpendRepository(directory),
          scopeId: 'p',
        );
        operation.observeAccount({
          'type': 'chatgpt',
          'email': 'test@example.invalid',
        });
        await operation.prepare(input: {'document': 'same'}, model: 'm');
        final permit = await operation.reserve(
          DirectorSpendKind.text,
          model: 'm',
          account: directorSpendAccount({
            'type': 'chatgpt',
            'email': 'test@example.invalid',
          }),
        );
        await operation.settle(permit, DirectorSpendOutcome.uncertain);
        await operation.plan(
          ['board'],
          1,
          prepared: {
            'board': DirectorEstimatedBoard(
              kind: DirectorEstimatedBoardKind.illustration,
            ),
          },
        );
        ai = FakeStudioAi();
        director = DirectorCubit(
          projectId: 'p',
          ai: ai,
          tools: Tools(),
          repository: Sessions(),
          model: () => 'm',
          effort: () => 'medium',
          spending: operation,
        );
        await director.load();
      });
      Widget panel({bool busy = false}) => MaterialApp(
        home: Scaffold(
          body: DirectorSpendPanel(
            director: director,
            state: director.state.copyWith(
              busy: busy,
              spending: operation.snapshot,
            ),
          ),
        ),
      );
      await tester.pumpWidget(panel());
      expect(find.textContaining('text 1/20'), findsOneWidget);
      expect(find.textContaining('Minimum remaining: 7'), findsOneWidget);
      expect(
        find.textContaining('Retries and repairs are additional.'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('director-spend-limits')));
      await tester.pumpAndSettle();
      expect(
        find.textContaining(
          'Failures, cancellations and uncertain results remain counted.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(operation.snapshot.record!.used(DirectorSpendKind.text), 1);
      expect(operation.snapshot.record!.limits.text, 20);
      await tester.pumpWidget(panel(busy: true));
      expect(
        tester
            .widget<TextButton>(
              find.descendant(
                of: find.byKey(const ValueKey('director-new-operation')),
                matching: find.byType(TextButton),
              ),
            )
            .onPressed,
        isNull,
      );
      expect(
        tester
            .widget<TextButton>(
              find.descendant(
                of: find.byKey(const ValueKey('director-spend-limits')),
                matching: find.byType(TextButton),
              ),
            )
            .onPressed,
        isNull,
      );
      await tester.pumpWidget(panel());
      await tester.tap(find.byKey(const ValueKey('director-new-operation')));
      await tester.pump();
      expect(operation.snapshot.newOperationRequested, true);
      expect(operation.snapshot.record!.used(DirectorSpendKind.text), 1);
      await tester.pumpWidget(const SizedBox.shrink());
      await disposeWidgetFixture(tester, () async {
        await director.close();
        await ai.close();
        await operation.close();
        await directory.delete(recursive: true);
      });
    },
  );
}
