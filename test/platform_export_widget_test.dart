import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/platform_export/presentation/platform_destination/platform_export_cubit.dart';
import 'package:mbsketch/features/output_variants/domain/output_composition.dart';
import 'package:mbsketch/features/platform_export/presentation/platform_destination/platform_destination_dialog.dart';

void main() {
  testWidgets(
    'stale named versions remain selectable and review uses the chosen version',
    (tester) async {
      tester.view.physicalSize = const Size(960, 1100);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final p = DoodleProject();
      final a = fitOutput(p, 1080, 1920).renamed('Manual A');
      final b = fitOutput(p, 1080, 1920).renamed('Manual B');
      final source = p.copyWith(
        scenes: [
          Scene(graphics: [Graphic(text: 'Changed artwork')]),
        ],
        outputVariants: [a, b],
      );
      final before = source.encode();
      final cubit = PlatformExportCubit()..toggle('shorts');
      addTearDown(cubit.close);
      String? reviewed;
      await tester.pumpWidget(
        BlocProvider.value(
          value: cubit,
          child: MaterialApp(
            home: Scaffold(
              body: PlatformDestinationDialog(
                project: source,
                duration: 120,
                mp4: true,
                onPrepare: (_, binding) async {
                  reviewed = binding.variant?.id;
                  return false;
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final choice = find.byType(DropdownButton<String>);
      await tester.ensureVisible(choice);
      await tester.tap(choice);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Manual B').last);
      await tester.pumpAndSettle();
      expect(cubit.state.preferred['1080:1920'], b.id);
      expect(find.text('Needs updating'), findsOneWidget);
      final review = find.text('Prepare and approve composition');
      await tester.ensureVisible(review);
      await tester.tap(review);
      await tester.pumpAndSettle();
      expect(reviewed, b.id);
      expect(source.encode(), before);
      expect(tester.takeException(), isNull);
    },
  );

  for (final language in ['en', 'ar']) {
    for (final brightness in Brightness.values) {
      testWidgets(
        'platform cards fit narrow $language $brightness without overflow',
        (tester) async {
          tester.view.resetPhysicalSize();
          tester.view.physicalSize = const Size(390, 844);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final cubit = PlatformExportCubit();
          addTearDown(cubit.close);
          await tester.pumpWidget(
            BlocProvider.value(
              value: cubit,
              child: MaterialApp(
                locale: Locale(language),
                supportedLocales: const [Locale('en'), Locale('ar')],
                localizationsDelegates: GlobalMaterialLocalizations.delegates,
                theme: ThemeData(brightness: brightness),
                home: Scaffold(
                  body: PlatformDestinationDialog(
                    project: DoodleProject(),
                    duration: 120,
                    mp4: true,
                    onPrepare: (_, _) async => false,
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(
            find.text(
              language == 'ar' ? 'تصدير مشروعك' : 'Export your project',
            ),
            findsOneWidget,
          );
          final firstDestination = find.text(
            language == 'ar' ? 'فيديو YouTube' : 'YouTube video',
          );
          await tester.tap(firstDestination);
          await tester.pumpAndSettle();
          expect(
            find.text(
              language == 'ar' ? 'تصدير الملفات (1)' : 'Export files (1)',
            ),
            findsOneWidget,
          );
          await tester.ensureVisible(firstDestination);
          await tester.tap(firstDestination);
          await tester.pumpAndSettle();
          await tester.ensureVisible(find.text('YouTube Shorts'));
          await tester.tap(find.text('YouTube Shorts'));
          await tester.pumpAndSettle();
          expect(cubit.state.selected, {'shorts'});
          final youtube = find.text(
            language == 'ar' ? 'فيديو YouTube' : 'YouTube video',
          );
          await tester.ensureVisible(youtube);
          await tester.tap(youtube);
          await tester.pumpAndSettle();
          expect(cubit.state.selected, {'shorts', 'youtube'});
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
