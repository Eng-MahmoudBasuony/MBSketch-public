import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/export_session/presentation/export/export_dialog.dart';

void main() {
  test('unsupported formats cannot be selected', () async {
    final cubit = ExportChoiceCubit({'mov', 'zip'}, initialFormat: 'zip');
    expect(cubit.state.format, 'zip');
    cubit.select('mp4');
    expect(cubit.state.format, 'zip');
    cubit.select('zip');
    expect(cubit.state.format, 'zip');
    await cubit.close();
  });
  for (final ar in [false, true]) {
    testWidgets('transparent export choices fit narrow dialog, Arabic=$ar', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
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
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async {
                  selected = await showDialog<String>(
                    context: context,
                    builder: (_) => const ExportDialog(
                      settings: ProjectSettings(
                        boardBackground: BoardBackground.transparent,
                      ),
                      projectTitle: 'My project',
                      duration: 3.5,
                      mp4: true,
                      proRes: true,
                    ),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      final mp4 = find.text('MP4 · H.264');
      await tester.ensureVisible(mp4);
      await tester.tap(mp4);
      await tester.pumpAndSettle();
      await tester.tap(find.text(ar ? 'بدء التصدير' : 'Start export'));
      await tester.pumpAndSettle();
      expect(selected, 'mov');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
