import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/design_system/presentation/settings/settings_widgets.dart';
import 'package:mbsketch/features/project_settings/presentation/project_settings/widgets/background_picker.dart';
import 'package:mbsketch/core/document/domain/project.dart';

void main() {
  testWidgets(
    'RTL settings action wraps long audio names and remains clickable',
    (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Directionality(
              textDirection: TextDirection.rtl,
              child: SizedBox(
                width: 280,
                child: SettingsAction(
                  icon: Icons.mic_none,
                  label: 'ملف تعليق صوتي طويل للمشهد الأول بصوت الراوي.wav',
                  onTap: () => tapped = true,
                ),
              ),
            ),
          ),
        ),
      );
      expect(find.byIcon(Icons.chevron_left_rounded), findsOneWidget);
      await tester.tap(find.byType(ListTile));
      expect(tapped, isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('stroke stepper preserves minimum and manual input', (
    tester,
  ) async {
    double width = .1;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, update) => StrokeWidthField(
              value: width,
              onChanged: (v) => update(() => width = v),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byTooltip('Decrease stroke width'));
    expect(width, .1);
    await tester.tap(find.byTooltip('Increase stroke width'));
    await tester.pump();
    expect(width, closeTo(.2, .001));
    await tester.enterText(find.byType(TextField), '3.75');
    await tester.pump();
    expect(width, 3.75);
  });
  testWidgets('compact RTL background picker shows selection and changes it', (
    tester,
  ) async {
    var settings = const ProjectSettings();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Directionality(
            textDirection: TextDirection.rtl,
            child: StatefulBuilder(
              builder: (context, update) => SingleChildScrollView(
                child: SizedBox(
                  width: 320,
                  child: BackgroundPicker(
                    settings: settings,
                    onChanged: (v) => update(
                      () => settings = settings.copyWith(boardBackground: v),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    await tester.tap(find.text('Transparent'));
    await tester.pump();
    expect(settings.isTransparent, isTrue);
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
