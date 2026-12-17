import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/text_editing/presentation/text_editor/text_editor_dialog.dart';

import 'text_focus_fixture.dart';

Future<void> exerciseFocusKeys(
  WidgetTester tester,
  String target,
  FocusNode Function() targetFocus,
  Future<void> Function() settle,
  void Function(String step) record,
) async {
  final dynamic dialog = tester.state(find.byType(TextEditorDialog));
  final text = dialog.text as TextEditingController;
  final selection = text.selection;
  final base = dialog.cubit.state.graphic.color as int;
  for (final key in [LogicalKeyboardKey.space, LogicalKeyboardKey.enter]) {
    if (target == 'swatch') {
      await tester.runAsync(() => tester.sendKeyEvent(key));
    } else {
      await tester.sendKeyEvent(key);
    }
    await settle();
    record(key == LogicalKeyboardKey.space ? 'space' : 'enter');
    expect(find.byType(TextEditorDialog), findsOneWidget);
    if (target == 'swatch') {
      expectSelectionColor(dialog.cubit.state.graphic, selection, base);
    }
  }
  if (target == 'swatch') {
    text.selection = const TextSelection.collapsed(offset: 1);
    await settle();
    await tester.runAsync(() => tester.sendKeyEvent(LogicalKeyboardKey.space));
    await settle();
    expect(dialog.cubit.state.graphic.color, 0xff000000);
  }

  Future<void> tab({bool reverse = false}) async {
    const shift = LogicalKeyboardKey.shiftLeft;
    if (reverse) await tester.sendKeyDownEvent(shift);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    if (reverse) await tester.sendKeyUpEvent(shift);
    await settle();
  }

  await tab(reverse: true);
  record('direct-shift-tab');
  expect(targetFocus().hasFocus, false);
  await tab();
  expect(targetFocus().hasFocus, true);
  await tab();
  record('tab');
  expect(targetFocus().hasFocus, false);
  await tab(reverse: true);
  record('shift-tab');
  expect(targetFocus().hasFocus, true);
}
