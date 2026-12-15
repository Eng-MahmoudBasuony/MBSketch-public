import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/startup/data/startup_artwork_assets.dart';
import 'package:mbsketch/features/startup/presentation/startup/widgets/startup_illustration.dart';
import 'package:mbsketch/features/startup/presentation/startup/startup_view.dart';
import 'package:mbsketch/features/design_system/presentation/theme/mbsketch_themes.dart';
import 'package:mbsketch/features/appearance/presentation/appearance/appearance_cubit.dart';

class _NonlinearCaptionScaler extends TextScaler {
  const _NonlinearCaptionScaler();
  @override
  double scale(double fontSize) => fontSize <= 1 ? fontSize : fontSize * 1.5;
  @override
  double get textScaleFactor => 1.5;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final artwork = StartupArtworkAssets();
  setUpAll(() async {
    await artwork.load();
    expect(artwork.isReady, true);
    for (final font in [
      ('Tajawal', 'assets/fonts/Tajawal-Regular.ttf'),
      ('Inter', 'assets/fonts/Inter-Regular.ttf'),
    ]) {
      await (FontLoader(font.$1)..addFont(rootBundle.load(font.$2))).load();
    }
  });
  tearDownAll(artwork.dispose);

  test(
    'shared viewBox centerline starts at actual line and ends at pencil tip',
    () {
      final first = StartupIllustrationGeometry.tangent(0).position;
      final last = StartupIllustrationGeometry.tangent(1).position;
      expect((first - const Offset(487, 591)).distance, lessThan(.01));
      expect(
        (last - StartupIllustrationGeometry.pencilTip).distance,
        lessThan(.01),
      );
      for (var i = 0; i <= 100; i++) {
        final tangent = StartupIllustrationGeometry.tangent(i / 100);
        expect(
          tangent.position.dx.isFinite && tangent.position.dy.isFinite,
          true,
        );
        expect(tangent.vector.distance, closeTo(1, .001));
      }
    },
  );

  test('stationary logo has no pencil fragment and paper has no original pencil shadow', () async {
    final logoBytes = (await artwork.logo!.toByteData())!.buffer.asUint8List();
    for (var y = 499; y < 522; y++) {
      for (var x = 1155; x < 1195; x++) {
        final index = ((y - 282) * artwork.logo!.width + x - 459) * 4;
        expect(
          logoBytes[index + 3],
          0,
          reason: 'Pencil foreground must not remain in stationary logo',
        );
      }
    }
    final paperBytes = (await artwork.paper!.toByteData())!.buffer
        .asUint8List();
    final shadow = (550 * artwork.paper!.width + 1160) * 4;
    final replacement = (550 * artwork.paper!.width + 1160 % 420) * 4;
    expect(
      paperBytes.sublist(shadow, shadow + 4),
      paperBytes.sublist(replacement, replacement + 4),
      reason: 'Hidden paper is reconstructed, not a stationary original shadow',
    );
  });

  testWidgets(
    'nonlinear accessibility scaling uses live Arabic caption, not bitmap',
    (tester) async {
      tester.view.physicalSize = StartupIllustrationGeometry.size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: MediaQuery(
            data: const MediaQueryData(
              disableAnimations: true,
              textScaler: _NonlinearCaptionScaler(),
            ),
            child: StartupView(artwork: artwork),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(RawImage), findsNothing);
      expect(find.text('نجهّز مساحة الرسم…'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  for (final language in ['ar', 'en']) {
    testWidgets('actual presentation reference content capture $language', (
      tester,
    ) async {
      tester.view.physicalSize = StartupIllustrationGeometry.size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final key = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(language),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: MBSketchThemes.build(
            Brightness.dark,
            language,
            AppearancePalette.reference,
          ),
          home: RepaintBoundary(
            key: key,
            child: MediaQuery(
              data: const MediaQueryData(disableAnimations: true),
              child: StartupView(artwork: artwork),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      if (language == 'ar') {
        expect(find.byType(RawImage), findsOneWidget);
        expect(
          find.byWidgetPredicate(
            (widget) =>
                widget is Semantics &&
                widget.properties.label == 'نجهّز مساحة الرسم…',
          ),
          findsOneWidget,
        );
        expect(
          find.text('نجهّز مساحة الرسم…'),
          findsNothing,
          reason:
              'No duplicate live caption over the localized reference asset',
        );
      } else {
        expect(find.byType(RawImage), findsNothing);
        expect(find.text('Preparing drawing space…'), findsOneWidget);
      }
      final boundary =
          key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = (await tester.runAsync(
        () => boundary.toImage(pixelRatio: 1),
      ))!;
      try {
        final data = await tester.runAsync(
          () => image.toByteData(format: ui.ImageByteFormat.png),
        );
        final target = File(
          'artifacts/review/reference-startup/flutter-final-$language.png',
        );
        target.parent.createSync(recursive: true);
        target.writeAsBytesSync(
          data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        );
      } finally {
        image.dispose();
      }
      await tester.pumpWidget(const SizedBox());
    });
  }

  for (final progress in [0.0, .5, 1.0]) {
    test('actual path-correlated painter capture at $progress', () async {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      StartupIllustrationPainter(
        artwork,
        AlwaysStoppedAnimation(progress),
      ).paint(canvas, StartupIllustrationGeometry.size);
      final picture = recorder.endRecording();
      final image = await picture.toImage(1672, 941);
      try {
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        File('artifacts/review/reference-startup/flutter-motion-$progress.png')
          ..parent.createSync(recursive: true)
          ..writeAsBytesSync(
            data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
          );
      } finally {
        image.dispose();
        picture.dispose();
      }
    });
  }
}
