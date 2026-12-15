import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/presentation/editor_window/bindings/document_shortcuts.dart';
import 'package:mbsketch/features/editor/presentation/editor_window/widgets/document_shortcut_scope.dart';

void main() {
  testWidgets(
    'plain shortcuts stay separate from Command and Control variants',
    (tester) async {
      final calls = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          home: DocumentShortcutScope(
            bindings: documentShortcuts(
              commands: {LogicalKeyboardKey.keyS: () => calls.add('save')},
              shiftedCommands: {
                LogicalKeyboardKey.keyS: () => calls.add('copy'),
              },
              plainKeys: {LogicalKeyboardKey.escape: () => calls.add('cancel')},
            ),
            child: const Focus(autofocus: true, child: SizedBox()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final modifier in [
        LogicalKeyboardKey.metaLeft,
        LogicalKeyboardKey.controlLeft,
      ]) {
        await tester.sendKeyDownEvent(modifier);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyUpEvent(modifier);
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      expect(calls, ['save', 'copy', 'save', 'copy', 'cancel']);
    },
  );

  testWidgets(
    'document shortcuts survive disposal of focused inspector input',
    (tester) async {
      var showInput = true;
      var plays = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (context, change) {
              return DocumentShortcutScope(
                bindings: {
                  const SingleActivator(LogicalKeyboardKey.space): () =>
                      plays++,
                },
                child: Focus(
                  autofocus: true,
                  child: Material(
                    child: Column(
                      children: [
                        if (showInput) const TextField(autofocus: true),
                        TextButton(
                          onPressed: () => change(() => showInput = false),
                          child: const Text('Remove input'),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.byType(TextField));
      await tester.pump();
      await tester.tap(find.byType(TextButton));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      expect(plays, 1);
    },
  );
  for (final direction in TextDirection.values) {
    testWidgets(
      'text input owns typing; document retains Space and Save $direction',
      (tester) async {
        final focus = FocusNode();
        final input = FocusNode();
        final controller = TextEditingController(text: 'word كلمة');
        var plays = 0, saves = 0;
        await tester.pumpWidget(
          MaterialApp(
            home: DocumentShortcutScope(
              bindings: {
                const SingleActivator(LogicalKeyboardKey.space): () => plays++,
                const SingleActivator(
                  LogicalKeyboardKey.keyS,
                  control: true,
                ): () =>
                    saves++,
              },
              child: Directionality(
                textDirection: direction,
                child: Focus(
                  focusNode: focus,
                  child: Material(
                    child: TextField(focusNode: input, controller: controller),
                  ),
                ),
              ),
            ),
          ),
        );
        input.requestFocus();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        expect(plays, 0);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        expect(saves, 1);
        controller.selection = const TextSelection.collapsed(offset: 2);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        expect(controller.selection.baseOffset, 1);
        focus.requestFocus();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        expect(plays, 1);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        focus.dispose();
        input.dispose();
        controller.dispose();
      },
    );
  }
}
