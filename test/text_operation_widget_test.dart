import 'support/ui_golden_profile.dart';
import 'support/legacy_demo_project.dart';
import 'support/async_test_driver.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/features/appearance/presentation/appearance/appearance_cubit.dart';
import 'package:mbsketch/features/editor/presentation/editor_window/editor_app.dart';
import 'package:mbsketch/app/bootstrap/mbsketch_app.dart';
import 'package:mbsketch/features/layers/presentation/layer_panel/widgets/layer_header.dart';
import 'package:mbsketch/features/text_editing/presentation/text_editor/text_editor_dialog.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  // Keep the historical Flutter host while specifying desktop layer targets.
  // Global platform changes alter unrelated dialogs and native integration.
  setUp(() => rootBundle.clear());
  setUpAll(() async {
    await initializeUiGoldenProfile();
    for (final font in [
      ('Inter', 'assets/fonts/Inter-Regular.ttf'),
      ('Tajawal', 'assets/fonts/Tajawal-Regular.ttf'),
      ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
    ]) {
      await (FontLoader(font.$1)..addFont(rootBundle.load(font.$2))).load();
    }
  });
  for (final language in ['en', 'ar']) {
    for (final theme in ['light', 'dark']) {
      testWidgets(
        '$language $theme text create/edit/cancel and history retain behavior',
        (tester) async {
          tester.view.physicalSize = const Size(1360, 900);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          tester.platformDispatcher.platformBrightnessTestValue =
              theme == 'dark' ? Brightness.dark : Brightness.light;
          addTearDown(
            tester.platformDispatcher.clearPlatformBrightnessTestValue,
          );
          final preferences = SharedPreferencesAsyncPlatform.instance;
          SharedPreferencesAsyncPlatform.instance =
              InMemorySharedPreferencesAsync.withData({
                'mbsketch.language': language,
              });
          addTearDown(() async {
            await tester.pumpWidget(const SizedBox());
            SharedPreferencesAsyncPlatform.instance = preferences;
          });
          await tester.pumpWidget(
            const LayerInteractionTheme(
              platform: TargetPlatform.macOS,
              child: MBSketchApp(
                demoProjectBuilder: legacyDemoProject,
                showDemo: true,
                initialAppearance: AppearanceState(
                  palette: AppearancePalette.classic,
                ),
              ),
            ),
          );
          final dynamic window = tester.state(find.byType(EditorWindow));
          final EditorCubit editor = window.editor;
          Future<void> settleOperation([Future<void>? operation]) async {
            var done = operation == null;
            operation?.whenComplete(() => done = true);
            await (() async {
              for (var i = 0; i < 300; i++) {
                await tester.runAsync(
                  () => Future<void>.delayed(const Duration(milliseconds: 10)),
                );
                // Only startup needs clock advancement; preserve the operation's
                // existing drain/gesture/playback timing once the UI is ready.
                await tester.pump(
                  window.ready == true
                      ? Duration.zero
                      : const Duration(milliseconds: 10),
                );
                if (done && !(editor.state.busy) && window.ready == true) break;
              }
              if (operation != null) {
                await pumpPendingOperation(tester, operation, maxFrames: 500);
              }
            })();
            await tester.pumpAndSettle();
          }

          await settleOperation();
          Future<void> settleDialog() async {
            await tester.pump(const Duration(milliseconds: 250));
            await (() async {
              for (var i = 0; i < 300; i++) {
                await tester.runAsync(
                  () => Future<void>.delayed(const Duration(milliseconds: 10)),
                );
                await tester.pump();
                final dynamic dialogState = tester.state(
                  find.byType(TextEditorDialog),
                );
                if (!dialogState.cubit.state.busy) break;
              }
            })();
            await tester.pump(const Duration(milliseconds: 300));
          }

          final original = editor.state.project;
          var operation = window.textEditor() as Future<void>;
          await settleDialog();
          final dialog = tester.widget<TextEditorDialog>(
            find.byType(TextEditorDialog),
          );
          expect(dialog.graphic.text, '');
          expect(dialog.graphic.fontSize, 20);
          await tester.enterText(
            find.byType(TextFormField).first,
            'حزم Packages 123',
          );
          await settleDialog();
          await expectLater(
            find.byType(MBSketchApp),
            matchesUiGoldenFile('goldens/text-create-$language-$theme.png'),
          );
          await tester.tap(find.text(language == 'ar' ? 'إلغاء' : 'Cancel'));
          await settleOperation(operation);
          expect(editor.state.project, same(original));

          operation = window.textEditor() as Future<void>;
          await settleDialog();
          await tester.enterText(
            find.byType(TextFormField).first,
            'حزم Packages 123',
          );
          await settleDialog();
          await tester.tap(
            find.descendant(
              of: find.byType(TextEditorDialog),
              matching: find.byType(FilledButton),
            ),
          );
          await settleOperation(operation);
          final added = editor.state.scene.graphics.last;
          expect(added.text, 'حزم Packages 123');
          expect(added.name, added.text);
          expect(added.fontSize, 20);
          expect(added.width, greaterThan(100));
          expect(added.height, inInclusiveRange(20, 40));
          expect(added.duration, 1);
          expect(editor.state.selection, {added.id});
          editor.undo();
          expect(editor.state.project, same(original));
          editor.redo();
          expect(editor.state.scene.graphics.last, same(added));
          await settleOperation();

          final beforeEdit = editor.state.project;
          operation = window.textEditor(added) as Future<void>;
          await settleDialog();
          expect(
            tester
                .widget<TextEditorDialog>(find.byType(TextEditorDialog))
                .editing,
            true,
          );
          await tester.enterText(
            find.byType(TextFormField).first,
            'نص Edited 456',
          );
          await settleDialog();
          await expectLater(
            find.byType(MBSketchApp),
            matchesUiGoldenFile('goldens/text-edit-$language-$theme.png'),
          );
          await tester.tap(
            find.descendant(
              of: find.byType(TextEditorDialog),
              matching: find.byType(FilledButton),
            ),
          );
          await settleOperation(operation);
          final edited = editor.state.scene.graphics.last;
          expect(edited.id, added.id);
          expect(edited.text, 'نص Edited 456');
          expect(edited.font, added.font);
          expect(edited.width, added.width);
          expect(edited.height, added.height);
          expect(edited.delay, added.delay);
          expect(edited.duration, added.duration);
          editor.undo();
          expect(editor.state.project, same(beforeEdit));
          editor.redo();
          expect(editor.state.scene.graphics.last, same(edited));
          // Intentional regression protection: a dialog result must not overwrite
          // a newer edit to the same element. Normal-path assertions above stay.
          operation = window.textEditor(edited) as Future<void>;
          await settleDialog();
          final newer = edited.copyWith(text: 'Newer محفوظ');
          editor.updateGraphic(newer);
          await tester.enterText(
            find.byType(TextFormField).first,
            'Older result',
          );
          await settleDialog();
          await tester.tap(
            find.descendant(
              of: find.byType(TextEditorDialog),
              matching: find.byType(FilledButton),
            ),
          );
          await settleOperation(operation);
          expect(editor.state.scene.graphics.last, same(newer));
          expect(
            find.text(
              language == 'ar'
                  ? 'تم تغيير هذا النص أو حذفه. افتحه مجددًا لتعديل النسخة الحالية.'
                  : 'This text changed or was removed. Reopen it to edit the latest version.',
            ),
            findsOneWidget,
          );

          operation = window.textEditor() as Future<void>;
          await settleDialog();
          editor.addScene();
          final switched = editor.state.project;
          await tester.enterText(
            find.byType(TextFormField).first,
            'Wrong scene',
          );
          await settleDialog();
          await tester.tap(
            find.descendant(
              of: find.byType(TextEditorDialog),
              matching: find.byType(FilledButton),
            ),
          );
          await settleOperation(operation);
          expect(editor.state.project, same(switched));
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
