import 'support/ui_golden_profile.dart';
import 'support/arb_catalog.dart';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/startup/data/startup_artwork_assets.dart';
import 'package:mbsketch/features/startup/presentation/startup/widgets/startup_illustration.dart';
import 'package:mbsketch/features/startup/presentation/startup/startup_view.dart';

late StartupArtworkAssets artwork;

Widget host({
  String language = 'en',
  Brightness brightness = Brightness.light,
  double scale = 1,
  bool reduceMotion = false,
  bool accessibleNavigation = false,
  String? error,
  VoidCallback? onRetry,
  ValueChanged<bool>? onBegin,
  ValueChanged<double>? onProgress,
  VoidCallback? onComplete,
  bool motionDone = false,
}) => MaterialApp(
  locale: Locale(language),
  supportedLocales: const [Locale('en'), Locale('ar')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  theme: ThemeData(
    brightness: brightness,
    fontFamily: language == 'ar' ? 'Tajawal' : 'Inter',
  ),
  home: Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(scale),
        disableAnimations: reduceMotion,
        accessibleNavigation: accessibleNavigation,
      ),
      child: StartupView(
        artwork: artwork,
        error: error,
        onRetry: onRetry,
        onBegin: onBegin,
        onProgress: onProgress,
        onComplete: onComplete,
        motionDone: motionDone,
      ),
    ),
  ),
);

void main() {
  setUpAll(() async {
    await initializeUiGoldenProfile();
    artwork = StartupArtworkAssets();
    await artwork.load();
    expect(artwork.error, isNull);
    expect(artwork.isReady, true);
    for (final font in [
      ('Inter', 'assets/fonts/Inter-Regular.ttf'),
      ('Tajawal', 'assets/fonts/Tajawal-Regular.ttf'),
      ('Outfit', 'assets/fonts/Outfit.ttf'),
      ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
    ]) {
      await (FontLoader(font.$1)..addFont(rootBundle.load(font.$2))).load();
    }
  });

  tearDownAll(() => artwork.dispose());

  Widget readyHost({
    bool reduced = false,
    bool accessible = false,
    String outside = 'before',
  }) => MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(
        disableAnimations: reduced,
        accessibleNavigation: accessible,
      ),
      child: Column(
        children: [
          Text(outside),
          const StartupReadyTransition(child: Text('Ready destination')),
        ],
      ),
    ),
  );

  testWidgets(
    'ready destination mounts immediately and parent rebuild does not restart fade',
    (tester) async {
      await tester.pumpWidget(readyHost());
      expect(find.text('Ready destination'), findsOneWidget);
      expect(tester.widget<Opacity>(find.byType(Opacity)).opacity, 0);
      await tester.pump(const Duration(milliseconds: 80));
      final midway = tester.widget<Opacity>(find.byType(Opacity)).opacity;
      expect(midway, greaterThan(0));
      expect(midway, lessThan(1));
      await tester.pumpWidget(readyHost(outside: 'changed'));
      expect(tester.widget<Opacity>(find.byType(Opacity)).opacity, midway);
      await tester.pump(const Duration(milliseconds: 80));
      expect(tester.widget<Opacity>(find.byType(Opacity)).opacity, 1);
      await tester.pumpWidget(readyHost(outside: 'again'));
      expect(tester.widget<Opacity>(find.byType(Opacity)).opacity, 1);
    },
  );

  for (final accessible in [false, true]) {
    testWidgets(
      'ready destination has no fade with reduced motion accessible=$accessible',
      (tester) async {
        await tester.pumpWidget(
          readyHost(reduced: !accessible, accessible: accessible),
        );
        expect(find.text('Ready destination'), findsOneWidget);
        expect(tester.widget<Opacity>(find.byType(Opacity)).opacity, 1);
        expect(tester.binding.transientCallbackCount, 0);
      },
    );
  }

  for (final language in ['en', 'ar']) {
    for (final brightness in Brightness.values) {
      for (final width in [360.0, 1000.0]) {
        testWidgets('startup golden $language ${brightness.name} $width', (
          tester,
        ) async {
          tester.view.physicalSize = Size(width, 700);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          await tester.pumpWidget(
            host(
              language: language,
              brightness: brightness,
              reduceMotion: true,
            ),
          );
          await tester.pumpAndSettle();
          await expectLater(
            find.byType(StartupView),
            matchesUiGoldenFile(
              'goldens/startup-$language-${brightness.name}-${width.toInt()}.png',
            ),
          );
          expect(tester.takeException(), isNull);
        });
      }
    }
  }

  testWidgets(
    'draw animation remains presentation-only and disposes its ticker',
    (tester) async {
      await tester.pumpWidget(host());
      expect(find.byType(StartupIllustration), findsOneWidget);
      expect(find.byType(FilledButton), findsNothing);
      expect(tester.binding.transientCallbackCount, 1);
      await tester.pump(const Duration(milliseconds: 900));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      expect(tester.binding.transientCallbackCount, 0);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'one finite cycle reports start, shared midpoint and completion then holds',
    (tester) async {
      final starts = <bool>[];
      final progresses = <double>[];
      var completions = 0;
      SchedulerPhase? completionPhase;
      Widget view({bool reduced = false, String? error}) => host(
        reduceMotion: reduced,
        error: error,
        onRetry: error == null ? null : () {},
        onBegin: starts.add,
        onProgress: progresses.add,
        onComplete: () {
          completions++;
          completionPhase = SchedulerBinding.instance.schedulerPhase;
        },
      );
      await tester.pumpWidget(view());
      final paint = tester.widget<CustomPaint>(
        find.descendant(
          of: find.byType(StartupIllustration),
          matching: find.byType(CustomPaint),
        ),
      );
      final painter = paint.painter! as StartupIllustrationPainter;
      expect(painter.clock.value, 0);
      expect(starts, [false]);
      // forward() starts in post-frame; establish its first ticker timestamp
      // before advancing the virtual clock by half of the finite cycle.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      // The first scheduled vsync may include a few elapsed milliseconds.
      // Bound the midpoint by one 60 Hz frame; prove exact shared progress
      // against the controller rather than hiding two independent clocks.
      final oneFrame =
          (1000 / 60) / StartupIllustrationGeometry.duration.inMilliseconds;
      expect(painter.clock.value, closeTo(.5, oneFrame));
      expect(
        progresses.last,
        StartupIllustrationGeometry.progress(painter.clock.value),
      );
      expect(completions, 0);
      await tester.pump(const Duration(milliseconds: 700));
      expect(painter.clock.value, 1);
      expect(progresses.last, 1);
      expect(completions, 1);
      expect(completionPhase, SchedulerPhase.postFrameCallbacks);
      expect(tester.binding.transientCallbackCount, 0);
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpWidget(view(error: 'Retryable failure'));
      await tester.pumpWidget(view());
      tester.view.physicalSize = const Size(560, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pump();
      tester.view.physicalSize = const Size(1360, 700);
      await tester.pump();
      await tester.pumpWidget(view(reduced: true));
      await tester.pumpWidget(view());
      await tester.pump(const Duration(seconds: 4));
      expect(starts, [false]);
      expect(completions, 1);
      expect(painter.clock.value, 1);
      expect(tester.binding.transientCallbackCount, 0);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'reduced motion reports one static completion with no later cycle',
    (tester) async {
      final starts = <bool>[];
      final progresses = <double>[];
      var completions = 0;
      Widget view(bool reduced) => host(
        reduceMotion: reduced,
        onBegin: starts.add,
        onProgress: progresses.add,
        onComplete: () => completions++,
      );
      await tester.pumpWidget(view(true));
      final finalPainting = tester.widget<CustomPaint>(
        find.descendant(
          of: find.byType(StartupIllustration),
          matching: find.byType(CustomPaint),
        ),
      );
      expect(
        (finalPainting.painter! as StartupIllustrationPainter).clock.value,
        1,
      );
      await tester.pumpAndSettle();
      expect(starts, [true]);
      expect(progresses.last, 1);
      expect(completions, 1);
      await tester.pumpWidget(view(false));
      await tester.pump(const Duration(seconds: 3));
      expect(starts, [true]);
      expect(completions, 1);
      expect(tester.binding.transientCallbackCount, 0);
    },
  );

  testWidgets(
    'mid-cycle failure stops at final frame; successful Retry never restarts',
    (tester) async {
      final starts = <bool>[];
      final progresses = <double>[];
      var completions = 0;
      Widget view({String? error, bool done = false}) => host(
        error: error,
        onRetry: error == null ? null : () {},
        motionDone: done,
        onBegin: starts.add,
        onProgress: progresses.add,
        onComplete: () => completions++,
      );
      await tester.pumpWidget(view());
      // The first ticker frame establishes time zero after post-frame start.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(progresses.last, greaterThan(0));
      expect(progresses.last, lessThan(1));
      await tester.pumpWidget(view(error: 'Retryable failure'));
      await tester.pumpAndSettle();
      expect(progresses.last, 1);
      expect(completions, 1);
      await tester.pumpWidget(view());
      await tester.pumpWidget(view(done: true));
      await tester.pumpWidget(view());
      await tester.pump(const Duration(seconds: 3));
      expect(starts, [false]);
      expect(completions, 1);
      expect(tester.binding.transientCallbackCount, 0);
      expect(tester.takeException(), isNull);
    },
  );

  for (final accessibility in [false, true]) {
    testWidgets(
      'reduced motion is static accessibleNavigation=$accessibility',
      (tester) async {
        await tester.pumpWidget(
          host(
            reduceMotion: !accessibility,
            accessibleNavigation: accessibility,
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.binding.transientCallbackCount, 0);
        expect(find.byType(StartupIllustration), findsOneWidget);
        final context = tester.element(find.byType(StartupView));
        expect(
          find.text(expectedUiText(context, 'Preparing drawing space…')),
          findsOneWidget,
        );
        await tester.pump(const Duration(seconds: 3));
        expect(tester.binding.hasScheduledFrame, isFalse);
      },
    );
  }

  testWidgets(
    'accessibility update finishes once and never restarts animation',
    (tester) async {
      await tester.pumpWidget(host());
      expect(tester.binding.transientCallbackCount, 1);
      await tester.pumpWidget(host(reduceMotion: true));
      await tester.pumpAndSettle();
      expect(tester.binding.transientCallbackCount, 0);
      await tester.pumpWidget(host());
      expect(tester.binding.transientCallbackCount, 0);
      await tester.pump(const Duration(seconds: 3));
      expect(tester.binding.hasScheduledFrame, false);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'failure stops drawing and exposes keyboard retry without owning it',
    (tester) async {
      var retries = 0;
      await tester.pumpWidget(host());
      await tester.pumpWidget(
        host(error: 'Localized safe error', onRetry: () => retries++),
      );
      await tester.pumpAndSettle();
      expect(tester.binding.transientCallbackCount, 0);
      expect(find.text('Localized safe error'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(retries, 1);
      expect(find.text('Localized safe error'), findsOneWidget);
      await tester.pumpWidget(host(reduceMotion: true));
      await tester.pumpAndSettle();
      expect(find.byType(FilledButton), findsNothing);
    },
  );

  for (final language in ['en', 'ar']) {
    for (final brightness in Brightness.values) {
      testWidgets('small scaled startup/error fits $language $brightness', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(280, 240);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          host(
            language: language,
            brightness: brightness,
            scale: 2,
            reduceMotion: true,
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final context = tester.element(find.byType(StartupView));
        expect(
          Directionality.of(context),
          language == 'ar' ? TextDirection.rtl : TextDirection.ltr,
        );
        await tester.pumpWidget(
          host(
            language: language,
            brightness: brightness,
            scale: 2,
            error: language == 'ar'
                ? 'تعذر بدء التطبيق. حاول مرة أخرى مع الاحتفاظ بمشروعك.'
                : 'Unable to start. Please retry while retaining your project.',
            onRetry: () {},
          ),
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byType(FilledButton));
        expect(tester.takeException(), isNull);
        expect(
          tester.getRect(find.byType(FilledButton)).right,
          lessThanOrEqualTo(280),
        );
      });
    }
  }
}
