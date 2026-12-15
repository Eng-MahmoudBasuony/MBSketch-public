import 'support/legacy_demo_project.dart';

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/editor/presentation/editor_window/editor_app.dart';
import 'package:mbsketch/app/bootstrap/mbsketch_app.dart';
import 'package:mbsketch/features/text_editing/presentation/text_editor/text_editor_dialog.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

Finder blackSwatch() => find.byWidgetPredicate(
  (w) =>
      w is Container &&
      w.constraints?.maxWidth == 36 &&
      w.decoration is BoxDecoration &&
      (w.decoration as BoxDecoration).color == const Color(0xff000000),
);

void main() {
  setUpAll(() async {
    for (final f in [
      ('Inter', 'assets/fonts/Inter-Regular.ttf'),
      ('Tajawal', 'assets/fonts/Tajawal-Regular.ttf'),
      ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
    ]) {
      await (FontLoader(f.$1)..addFont(rootBundle.load(f.$2))).load();
    }
  });
  for (final language in ['en', 'ar']) {
    for (final width in [560.0, 1360.0]) {
      testWidgets('real text focus $language $width', (tester) async {
        rootBundle.clear();
        final prefs = SharedPreferencesAsyncPlatform.instance;
        SharedPreferencesAsyncPlatform.instance =
            InMemorySharedPreferencesAsync.withData({
              'mbsketch.language': language,
            });
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(() async {
          await tester.pumpWidget(const SizedBox());
          SharedPreferencesAsyncPlatform.instance = prefs;
        });
        await tester.pumpWidget(
          const MBSketchApp(
            demoProjectBuilder: legacyDemoProject,
            showDemo: true,
          ),
        );
        final dynamic window = tester.state(find.byType(EditorWindow));
        final EditorCubit editor = window.editor;
        Future<void> settle() async {
          await (() async {
            for (var i = 0; i < 300; i++) {
              await tester.runAsync(
                () => Future<void>.delayed(const Duration(milliseconds: 10)),
              );
              await tester.pump(const Duration(milliseconds: 30));
              final dialogs = find.byType(TextEditorDialog);
              final dynamic dialog = dialogs.evaluate().isEmpty
                  ? null
                  : tester.state(dialogs);
              if (!editor.state.busy &&
                  window.ready == true &&
                  (dialog == null || !dialog.cubit.state.busy)) {
                break;
              }
            }
          })();
          await tester.pumpAndSettle();
        }

        await settle();
        final original = Graphic(
          text: 'عربي English draft 123',
          color: 0xffe53935,
        );
        editor.add(original);
        await settle();
        final project = editor.state.project;
        final store = window.art;
        final rows = <Map<String, Object?>>[];
        for (final target in ['swatch', 'text', 'size']) {
          for (final cross in [false, true]) {
            tester.view.physicalSize = Size(width, 900);
            final keyCount = tester.binding.buildOwner!.globalKeyCount;
            final operation = window.textEditor(original) as Future<void>;
            await settle();
            final dynamic dialog = tester.state(find.byType(TextEditorDialog));
            final text = dialog.text as TextEditingController;
            final size = dialog.size as TextEditingController;
            text.selection = const TextSelection(
              baseOffset: 1,
              extentOffset: 4,
            );
            await settle();
            Finder field(String kind) => find.byWidgetPredicate(
              (w) =>
                  w is EditableText &&
                  w.controller == (kind == 'text' ? text : size),
            );
            FocusNode targetFocus() => target == 'swatch'
                ? Focus.of(tester.element(blackSwatch()))
                : tester.widget<EditableText>(field(target)).focusNode;
            await tester.ensureVisible(
              target == 'swatch' ? blackSwatch() : field(target),
            );
            targetFocus().requestFocus();
            await settle();
            expect(targetFocus().hasFocus, true);
            final draft = dialog.cubit.state.graphic;
            final selection = text.selection;
            size.selection = const TextSelection(
              baseOffset: 0,
              extentOffset: 1,
            );
            final sizeSelection = size.selection;
            Map<String, Object?> state(String step) {
              final primary = FocusManager.instance.primaryFocus;
              final context = primary?.context;
              final ancestors = <String>[];
              final contents = <String>[];
              void describe(Element e) {
                final w = e.widget;
                if (w is Text && w.data != null) contents.add(w.data!);
                if (w is Container &&
                    w.constraints?.maxWidth == 36 &&
                    w.decoration is BoxDecoration) {
                  contents.add(
                    'swatch:${(w.decoration as BoxDecoration).color?.toARGB32()}',
                  );
                }
                e.visitChildElements(describe);
              }

              if (primary is! FocusScopeNode && context is Element) {
                context.visitChildElements(describe);
              }
              context?.visitAncestorElements((element) {
                ancestors.add(element.widget.runtimeType.toString());
                return ancestors.length < 8;
              });
              return {
                'target': target,
                'cross': cross,
                'step': step,
                'targetFocus': targetFocus().hasFocus,
                'primaryLabel': primary?.debugLabel,
                'primaryType': primary.runtimeType.toString(),
                'textFocused': tester
                    .widget<EditableText>(field('text'))
                    .focusNode
                    .hasFocus,
                'sizeFocused': tester
                    .widget<EditableText>(field('size'))
                    .focusNode
                    .hasFocus,
                'inputConnected': tester.testTextInput.hasAnyClients,
                'ancestors': ancestors,
                'focusContents': contents,
                'color': dialog.cubit.state.graphic.color,
                'selection': [
                  text.selection.baseOffset,
                  text.selection.extentOffset,
                ],
              };
            }

            rows.add(state('before'));
            tester.view.physicalSize = Size(
              cross ? (width == 560 ? 1360 : 560) : width,
              900,
            );
            await settle();
            rows.add(state('after-resize'));
            expect(dialog.text, same(text));
            expect(dialog.size, same(size));
            expect(dialog.cubit.state.graphic, same(draft));
            expect(text.selection, selection);
            expect(size.selection, sizeSelection);
            expect(window.editor, same(editor));
            expect(window.art, same(store));
            expect(editor.state.project, same(project));
            if (cross) {
              for (final nextWidth in [width, width == 560 ? 1360.0 : 560.0]) {
                tester.view.physicalSize = Size(nextWidth, 900);
                await settle();
                expect(targetFocus().hasFocus, true);
                expect(dialog.cubit.state.graphic, same(draft));
                expect(text.selection, selection);
                expect(size.selection, sizeSelection);
                expect(window.art, same(store));
                rows.add(state('repeat-resize-$nextWidth'));
              }
            }
            // Continuity is behavioral; no FocusNode identity is required.
            expect(targetFocus().hasFocus, true);
            if (target != 'swatch') {
              expect(tester.testTextInput.hasAnyClients, true);
            }
            if (target == 'swatch') {
              await tester.runAsync(
                () => tester.sendKeyEvent(LogicalKeyboardKey.space),
              );
              await settle();
              rows.add(state('space'));
              expect(dialog.cubit.state.graphic.color, 0xff000000);
              await tester.runAsync(
                () => tester.sendKeyEvent(LogicalKeyboardKey.enter),
              );
              await settle();
              rows.add(state('enter'));
              expect(find.byType(TextEditorDialog), findsOneWidget);
              expect(dialog.cubit.state.graphic.color, 0xff000000);
            }
            if (target != 'swatch') {
              for (final key in [
                LogicalKeyboardKey.space,
                LogicalKeyboardKey.enter,
              ]) {
                await tester.sendKeyEvent(key);
                await settle();
                rows.add(
                  state(key == LogicalKeyboardKey.space ? 'space' : 'enter'),
                );
                expect(find.byType(TextEditorDialog), findsOneWidget);
              }
            }
            await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
            await tester.sendKeyEvent(LogicalKeyboardKey.tab);
            await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
            await settle();
            rows.add(state('direct-shift-tab'));
            expect(targetFocus().hasFocus, false);
            await tester.sendKeyEvent(LogicalKeyboardKey.tab);
            await settle();
            expect(targetFocus().hasFocus, true);
            await tester.sendKeyEvent(LogicalKeyboardKey.tab);
            await settle();
            rows.add(state('tab'));
            expect(targetFocus().hasFocus, false);
            await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
            await tester.sendKeyEvent(LogicalKeyboardKey.tab);
            await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
            await settle();
            rows.add(state('shift-tab'));
            expect(targetFocus().hasFocus, true);
            if (target != 'swatch') {
              final value = target == 'text' ? 'عربي edited English' : '49';
              tester.testTextInput.enterText(value);
              await settle();
              expect((target == 'text' ? text : size).text, value);
              if (target == 'text') {
                expect(dialog.cubit.state.graphic.text, value);
              } else {
                expect(dialog.cubit.state.graphic.fontSize, 49);
              }
            }
            // Compare disposal at the same editor layout; its own responsive
            // panels legitimately contain different numbers of GlobalKeys.
            tester.view.physicalSize = Size(width, 900);
            await settle();
            Navigator.of(tester.element(find.byType(TextEditorDialog))).pop();
            await settle();
            await operation;
            expect(find.byType(TextEditorDialog), findsNothing);
            expect(tester.binding.buildOwner!.globalKeyCount, keyCount);
            expect(editor.state.project, same(project));
            expect(tester.takeException(), isNull);
          }
        }
        final output = Platform.environment['MBSKETCH_FOCUS_CAPTURE'];
        if (output != null) {
          await tester.runAsync(() async {
            await Directory(output).create(recursive: true);
            await File('$output/$language-${width.toInt()}.json')
                .writeAsString(jsonEncode(rows));
          });
        }
      });
    }
  }
}
