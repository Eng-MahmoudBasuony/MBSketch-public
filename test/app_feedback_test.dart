import 'package:flutter/material.dart';

import 'dart:ui' show PointerDeviceKind;

import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/design_system/presentation/feedback/app_feedback.dart';

void main() {
  for (final language in ['en', 'ar']) {
    for (final brightness in Brightness.values) {
      testWidgets(
        'feedback is compact and nonblocking in $language $brightness',
        (tester) async {
          await tester.binding.setSurfaceSize(const Size(340, 640));
          addTearDown(() => tester.binding.setSurfaceSize(null));
          late BuildContext context;
          var taps = 0;
          await tester.pumpWidget(
            MaterialApp(
              locale: Locale(language),
              supportedLocales: const [Locale('en'), Locale('ar')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              theme: ThemeData(brightness: brightness),
              home: Builder(
                builder: (c) {
                  context = c;
                  return Scaffold(
                    body: Align(
                      alignment: Alignment.bottomCenter,
                      child: TextButton(
                        onPressed: () => taps++,
                        child: const Text('Canvas action'),
                      ),
                    ),
                  );
                },
              ),
            ),
          );
          final message = language == 'ar'
              ? 'تم تحديث المشروع'
              : 'Project updated';
          AppFeedback.show(context, message, kind: FeedbackKind.success);
          AppFeedback.show(context, message, kind: FeedbackKind.success);
          await tester.pump();
          expect(find.text(message), findsOneWidget);
          expect(find.byType(SnackBar), findsNothing);
          expect(tester.getRect(find.text(message)).bottom, lessThan(320));
          await tester.tap(find.text('Canvas action'));
          expect(taps, 1);
          await tester.pump(const Duration(seconds: 4));
          expect(find.text(message), findsNothing);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
        },
      );
    }
  }
  testWidgets(
    'progress updates in place, errors persist and actions run once',
    (tester) async {
      late BuildContext context;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (c) {
              context = c;
              return const Scaffold();
            },
          ),
        ),
      );
      AppFeedback.show(
        context,
        'Preparing',
        id: 'operation',
        kind: FeedbackKind.progress,
        progress: .25,
      );
      await tester.pump();
      AppFeedback.show(
        context,
        'Converting',
        id: 'operation',
        kind: FeedbackKind.progress,
        progress: .75,
      );
      await tester.pump();
      expect(find.text('Preparing'), findsNothing);
      expect(
        tester
            .widget<LinearProgressIndicator>(
              find.byType(LinearProgressIndicator),
            )
            .value,
        .75,
      );
      var retries = 0;
      AppFeedback.show(
        context,
        'Failed',
        id: 'operation',
        kind: FeedbackKind.error,
        actionLabel: 'Retry',
        onAction: () => retries++,
      );
      await tester.pump();
      await tester.pump(const Duration(minutes: 1));
      expect(find.text('Failed'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);
      await tester.tap(find.text('Retry'));
      await tester.pump();
      expect(retries, 1);
      expect(find.text('Failed'), findsNothing);
      AppFeedback.show(
        context,
        'Saved',
        id: 'operation',
        kind: FeedbackKind.success,
      );
      await tester.pump();
      await tester.pumpWidget(
        const SizedBox(),
      ); // disposal cancels active timers
      await tester.pump(const Duration(seconds: 5));
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'accessible navigation keeps feedback until dismissal and works over dialogs',
    (tester) async {
      late BuildContext context;
      await tester.pumpWidget(
        MaterialApp(
          builder: (c, child) => MediaQuery(
            data: MediaQuery.of(c).copyWith(
              accessibleNavigation: true,
              textScaler: const TextScaler.linear(2),
            ),
            child: child!,
          ),
          home: Builder(
            builder: (c) {
              context = c;
              return const Scaffold();
            },
          ),
        ),
      );
      showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          content: TextButton(
            onPressed: () =>
                AppFeedback.show(c, 'Copied', kind: FeedbackKind.success),
            child: const Text('Copy'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Copy'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 30));
      expect(find.text('Copied'), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.pump();
      expect(find.text('Copied'), findsNothing);
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets('hover pauses expiry and repeated updates reset the deadline', (
    tester,
  ) async {
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (c) {
            context = c;
            return const Scaffold();
          },
        ),
      ),
    );
    AppFeedback.show(context, 'Saved', id: 'save', kind: FeedbackKind.success);
    await tester.pump();
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: tester.getCenter(find.text('Saved')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 10));
    expect(find.text('Saved'), findsOneWidget);
    await mouse.moveTo(const Offset(1, 1));
    await tester.pump(const Duration(seconds: 2));
    AppFeedback.show(
      context,
      'Updated',
      id: 'save',
      kind: FeedbackKind.success,
    );
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Updated'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Updated'), findsNothing);
    await mouse.removePointer();
    await tester.pumpWidget(const SizedBox());
  });
}
