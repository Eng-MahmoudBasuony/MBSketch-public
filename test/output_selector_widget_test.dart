import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/output_variants/domain/output_composition.dart';
import 'package:mbsketch/features/export_session/presentation/export/export_dialog.dart';
import 'package:mbsketch/features/export_session/presentation/export/widgets/output_version_selector.dart';

void main() {
  for (final ar in [false, true]) {
    testWidgets(
      'output selection remains usable in narrow dialog and disables empty export ar=$ar',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final p = DoodleProject(
          scenes: [
            Scene(graphics: [Graphic(width: 10, height: 10)]),
          ],
        );
        final variant = fitOutput(
          p,
          1080,
          1920,
          name:
              'A long descriptive portrait output version for the same artwork',
        );
        final saved = p.copyWith(outputVariants: [variant]);
        String? selected;
        await tester.pumpWidget(
          MaterialApp(
            locale: Locale(ar ? 'ar' : 'en'),
            supportedLocales: const [Locale('ar'), Locale('en')],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: Scaffold(
              body: ExportDialog(
                settings: p.settings,
                projectTitle: p.title,
                duration: 3,
                mp4: true,
                proRes: true,
                canExport: false,
                outputControls: OutputVersionSelector(
                  project: saved,
                  output: variant,
                  batch: true,
                  batchIds: const {},
                  onSelect: (v) => selected = v,
                  onRemove: () {},
                  onBatch: (_) {},
                  onBatchItem: (_, selected) {},
                  onPrepare: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final start = find.widgetWithText(
          FilledButton,
          ar ? 'بدء التصدير' : 'Start export',
        );
        expect(tester.widget<FilledButton>(start).onPressed, isNull);
        expect(tester.takeException(), isNull);
        final dropdown = find.byType(DropdownButtonFormField<String>);
        await tester.ensureVisible(dropdown);
        await tester.tap(dropdown);
        await tester.pumpAndSettle();
        await tester.tap(
          find.text(ar ? 'التوزيع الأصلي ✓' : 'Original composition ✓').last,
        );
        await tester.pumpAndSettle();
        expect(selected, '');
        expect(tester.takeException(), isNull);
      },
    );
  }
}
