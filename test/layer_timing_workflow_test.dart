import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'selected_geometry_workflow_test.dart' show SelectedGeometryFixture;

void main() {
  setUpAll(SelectedGeometryFixture.fonts);
  for (final config in [
    (locale: 'en', width: 1360.0, locked: false, visible: true),
    (locale: 'ar', width: 560.0, locked: true, visible: false),
  ]) {
    testWidgets('actual layer timing values and history ${config.locale}', (
      tester,
    ) async {
      final f = await SelectedGeometryFixture.open(
        tester,
        locale: config.locale,
        timing: true,
        width: config.width,
        locked: config.locked,
        visible: config.visible,
      );
      final original = f.editor.state.project;
      final unrelated = f.value('unrelated');
      final initial = f.value();
      for (final label in ['Delay (s)', 'Duration (s)']) {
        expect(f.inputWidget(label).textDirection, TextDirection.ltr);
      }
      await f.input('Delay (s)', '-2');
      expect(f.value().delay, 0);
      await f.input('Duration (s)', '4000');
      expect(f.value().duration, 3600);
      await f.input('Delay (s)', '1.25');
      expect(f.value().delay, 1.25);
      await f.input('Duration (s)', '0');
      expect(f.value().duration, 0);
      expect(f.value().locked, initial.locked);
      expect(f.value().visible, initial.visible);
      expect(f.value().width, initial.width);
      expect(f.value('unrelated'), same(unrelated));
      final changed = f.editor.state.project;
      await f.blur();
      f.editor.undo();
      expect(f.value().duration, 3600);
      expect(f.editor.state.selection, isEmpty);
      f.editor.redo();
      expect(f.editor.state.project, same(changed));
      for (var i = 0; i < 4; i++) {
        f.editor.undo();
      }
      expect(f.editor.state.project, same(original));
      expect(tester.takeException(), isNull);
    });

    testWidgets('actual timing draft and traversal ${config.locale}', (
      tester,
    ) async {
      final f = await SelectedGeometryFixture.open(
        tester,
        locale: config.locale,
        timing: true,
        width: config.width,
      );
      final original = f.editor.state.project;
      for (final invalid in ['1e', 'NaN', 'Infinity', 'bad']) {
        await f.input('Delay (s)', invalid);
        expect(f.editor.state.project, same(original));
      }
      await f.input('Delay (s)', '2.');
      final input = f.inputWidget('Delay (s)');
      expect(input.focusNode!.hasFocus, isTrue);
      input.controller!.selection = const TextSelection(
        baseOffset: 0,
        extentOffset: 1,
      );
      final selected = input.controller!.selection;
      f.editor.updateGraphic(f.value('unrelated').copyWith(x: 88));
      await f.settle();
      expect(f.inputWidget('Delay (s)').controller, same(input.controller));
      expect(f.inputWidget('Delay (s)').focusNode, same(input.focusNode));
      expect(input.controller!.text, '2.');
      expect(input.controller!.selection, selected);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await f.settle();
      expect(f.inputWidget('Duration (s)').focusNode!.hasFocus, isTrue);
      expect(input.controller!.text, '2');
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await f.settle();
      expect(input.focusNode!.hasFocus, isTrue);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await f.settle();
      expect(input.focusNode!.hasFocus, isFalse);
      expect(tester.takeException(), isNull);
    });
  }

  for (final locale in ['en', 'ar']) {
    testWidgets('timing callback preserves original captured graphic $locale', (
      tester,
    ) async {
      final f = await SelectedGeometryFixture.open(
        tester,
        locale: locale,
        timing: true,
      );
      final original = f.value();
      final callback = f.inputWidget('Delay (s)').onChanged!;
      f.editor.updateGraphic(original.copyWith(x: 99));
      // Invoke the original real field callback before the scheduled rebuild.
      // Characterize captured-g policy; this extraction does not repair it.
      callback('2.5');
      expect(f.value().delay, 2.5);
      expect(f.value().x, original.x);
      await f.settle();
      final updatedCallback = f.inputWidget('Duration (s)').onChanged!;
      updatedCallback('3.25');
      expect(f.value().delay, 2.5);
      expect(f.value().duration, 3.25);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('unselected timing survives multiple selection and reordering', (
    tester,
  ) async {
    final f = await SelectedGeometryFixture.open(tester);
    f.editor.select('selected');
    f.editor.select('unrelated', additive: true);
    await f.settle();
    await f.input('Duration (s)', '3.5');
    expect(f.value().duration, 3.5);
    expect(f.value('unrelated').duration, isNot(3.5));
    f.editor.reorderGraphic(1, 0);
    await f.settle();
    final scrollable = find
        .descendant(
          of: find.byType(ReorderableListView),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      f.card('selected'),
      160,
      scrollable: scrollable,
    );
    await f.settle();
    await f.input('Delay (s)', '4.25');
    expect(f.value().delay, 4.25);
    expect(f.value('unrelated').delay, isNot(4.25));
    f.editor.select('unrelated');
    await f.settle();
    await f.input('Duration (s)', '5', id: 'unrelated');
    expect(f.value('unrelated').duration, 5);
    expect(f.value().duration, 3.5);
    expect(f.editor.state.selection, {'unrelated'});
    expect(tester.takeException(), isNull);
  });
}
