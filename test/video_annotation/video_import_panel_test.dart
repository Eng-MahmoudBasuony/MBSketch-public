import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/design_system/presentation/buttons/app_button.dart';
import 'package:mbsketch/features/video_annotation/presentation/workspace/video_workspace_import_cubit.dart';
import 'package:mbsketch/features/video_annotation/presentation/workspace/widgets/video_import_panel.dart';
import 'package:mbsketch/l10n/app_strings.dart';

void main() {
  for (final locale in AppLocalizations.supportedLocales) {
    testWidgets(
      'video import retry respects cleanup and loading in ${locale.languageCode}',
      (tester) async {
        var calls = 0;
        final labels = lookupAppLocalizations(locale);
        Future<void> render(
          VideoWorkspaceImportPhase phase, {
          Object? cleanupError,
        }) async {
          await tester.pumpWidget(
            MaterialApp(
              locale: locale,
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              home: Scaffold(
                body: VideoImportPanel(
                  state: VideoWorkspaceImportState(
                    phase: phase,
                    cleanupError: cleanupError,
                  ),
                  onImport: () => calls++,
                ),
              ),
            ),
          );
          await tester.pump();
        }

        await render(VideoWorkspaceImportPhase.inspecting);
        expect(
          find.text(labels.checkingVideoFramesSourceIdentity),
          findsOneWidget,
        );
        expect(find.byType(AppButton), findsNothing);
        await render(
          VideoWorkspaceImportPhase.failed,
          cleanupError: StateError('lease'),
        );
        expect(
          find.text(labels.closeWorkspaceRetryImportingVideo),
          findsOneWidget,
        );
        expect(
          tester.widget<AppButton>(find.byType(AppButton)).onPressed,
          isNull,
        );
        await render(VideoWorkspaceImportPhase.failed);
        expect(find.text(labels.videoCouldNotPrepared), findsOneWidget);
        await tester.tap(find.byType(AppButton));
        await tester.pumpAndSettle();
        expect(calls, 1);
      },
    );
  }
}
