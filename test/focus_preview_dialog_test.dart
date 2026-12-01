import 'support/arb_catalog.dart';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/features/focus/presentation/focus_editor/focus_dialog.dart';
import 'package:mbsketch/features/segment_preview/domain/preview_range.dart';
import 'package:mbsketch/features/segment_preview/presentation/preview_range/preview_range_dialog.dart';

void main() {
  testWidgets(
    'rounded fractional endpoint stays clamped and can preview with a short range',
    (tester) async {
      final artwork = ArtworkStore();
      addTearDown(artwork.dispose);
      final project = DoodleProject(scenes: [Scene(holdDuration: 4.006)]);
      final plan = (await tester.runAsync(
        () => ProjectPlan.build(project, artwork),
      ))!;
      BuildContext? host;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              host = context;
              return const Scaffold();
            },
          ),
        ),
      );
      final result = showDialog<PreviewRange>(
        context: host!,
        builder: (_) => PreviewRangeDialog(
          plan: plan,
          sceneIndex: 0,
          selection: const {},
          initial: PreviewRange(3.8, plan.duration),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField).at(1)).controller!.text,
        '4.01',
      );
      expect(
        tester.widget<TextField>(find.byType(TextField).at(1)).textDirection,
        TextDirection.ltr,
      );
      final slider = tester.widget<RangeSlider>(find.byType(RangeSlider));
      expect(slider.max - slider.min, lessThan(1.1));
      await tester.tap(find.text('Preview'));
      await tester.pumpAndSettle();
      final range = await result;
      expect(range, isNotNull);
      expect(range!.end, plan.duration);
      expect(tester.takeException(), isNull);
    },
  );
  for (final config in [
    (language: 'ar', height: 700.0),
    (language: 'en', height: 700.0),
    (language: 'ar', height: 560.0),
    (language: 'en', height: 560.0),
  ]) {
    final language = config.language;
    testWidgets(
      'narrow $language ${config.height} focus and range validate without document mutation',
      (tester) async {
        tester.view.physicalSize = Size(320, config.height);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final target = Graphic(
          id: 'target',
          name: 'عنصر Element',
          duration: 2,
          svg: '<svg width="100" height="50"><path d="M0 0L100 50"/></svg>',
        );
        final scene = Scene(
          graphics: [target],
          cameras: [CameraMove(start: 2, end: 4)],
        );
        final project = DoodleProject(scenes: [scene]);
        final original = project.encode();
        final artwork = ArtworkStore();
        addTearDown(artwork.dispose);
        final plan = (await tester.runAsync(
          () => ProjectPlan.build(project, artwork),
        ))!;
        BuildContext? host;
        await tester.pumpWidget(
          MaterialApp(
            locale: Locale(language),
            supportedLocales: const [Locale('ar'), Locale('en')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: Builder(
              builder: (context) {
                host = context;
                return const Scaffold();
              },
            ),
          ),
        );
        showDialog<void>(
          context: host!,
          builder: (_) => FocusDialog(
            scene: scene,
            settings: project.settings,
            target: target,
            defaultStart: 2,
          ),
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byWidgetPredicate(
            (w) =>
                w is TextField &&
                w.decoration?.labelText ==
                    expectedUiText(host!, 'Focus transition (s)'),
          ),
        );
        await tester.enterText(
          find.byWidgetPredicate(
            (w) =>
                w is TextField &&
                w.decoration?.labelText ==
                    expectedUiText(host!, 'Focus transition (s)'),
          ),
          'NaN',
        );
        await tester.tap(find.text(expectedUiText(host!, 'Apply')));
        await tester.pumpAndSettle();
        expect(
          find.text(expectedUiText(host!, 'Enter a valid time.')),
          findsOneWidget,
        );
        await tester.ensureVisible(
          find.byWidgetPredicate(
            (w) =>
                w is TextField &&
                w.decoration?.labelText ==
                    expectedUiText(host!, 'Focus transition (s)'),
          ),
        );
        await tester.enterText(
          find.byWidgetPredicate(
            (w) =>
                w is TextField &&
                w.decoration?.labelText ==
                    expectedUiText(host!, 'Focus transition (s)'),
          ),
          '0.8',
        );
        await tester.tap(find.text(expectedUiText(host!, 'Apply')));
        await tester.pumpAndSettle();
        expect(
          find.text(
            expectedUiText(
              host!,
              'Focus overlaps an existing camera effect. Choose another time.',
            ),
          ),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        await tester.tap(find.text(expectedUiText(host!, 'Cancel')));
        await tester.pumpAndSettle();
        showDialog<void>(
          context: host!,
          builder: (_) => PreviewRangeDialog(
            plan: plan,
            sceneIndex: 0,
            selection: {'target'},
            initial: PreviewRange.selected(plan, 0, {'target'}),
          ),
        );
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextFormField).first, '-1');
        await tester.tap(find.text(expectedUiText(host!, 'Preview')));
        await tester.pumpAndSettle();
        expect(
          find.text(expectedUiText(host!, 'Enter a valid time.')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        await tester.tap(find.text(expectedUiText(host!, 'Cancel')));
        await tester.pumpAndSettle();
        expect(project.encode(), original);
        expect(find.byType(AlertDialog), findsNothing);
      },
    );
  }
}
