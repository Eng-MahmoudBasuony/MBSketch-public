import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/text_editing/presentation/text_editor/text_editor_dialog.dart';

import 'support/text_focus_fixture.dart';
import 'support/text_focus_trace.dart';
import 'support/text_focus_keys.dart';

void main() {
  setUpAll(loadFocusFonts);
  for (final language in ['en', 'ar']) {
    for (final width in [560.0, 1360.0]) {
      testWidgets('real text focus $language $width', (tester) async {
        final (:window, :editor, :original, :settle) = await openFocusFixture(
          tester,
          language,
          width,
        );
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
            Map<String, Object?> state(String step) => focusTrace(
              tester,
              target,
              cross,
              step,
              targetFocus,
              field,
              text,
              dialog.cubit.state.graphic.color,
            );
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
            await exerciseFocusKeys(
              tester,
              target,
              targetFocus,
              settle,
              (step) => rows.add(state(step)),
            );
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
        await saveTrace(tester, language, width, rows);
      });
    }
  }
}
