import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/core/document/domain/image_element.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/document/domain/raster_artwork.dart';
import 'package:mbsketch/features/design_system/presentation/fields/numeric_field.dart';
import 'package:mbsketch/features/text_editing/presentation/text_editor/text_editor_dialog.dart';
import 'package:mbsketch/features/layers/presentation/layer_panel/layer_panel_cubit.dart';

import 'image_elements_test.dart' show docsPng;
import 'library_sidebar_workflow_test.dart';

/// Actual selected layer consumer; borrowing the established app fixture only.
class SelectedGeometryFixture {
  SelectedGeometryFixture(this.base);
  final LibrarySidebarFixture base;
  dynamic get window => base.window;
  EditorCubit get editor => base.editor;
  WidgetTester get tester => base.tester;
  static late String rasterPng;
  static Future<void> fonts() async {
    await LibrarySidebarFixture.fonts();
    rasterPng = base64Encode(await docsPng());
  }

  static Graphic graphic(
    String kind, {
    String id = 'selected',
    bool locked = false,
    bool visible = true,
  }) => Graphic(
    id: id,
    name: 'Geometry $kind هندسة',
    width: 120,
    height: 60,
    x: 12,
    y: 24,
    locked: locked,
    visible: visible,
    svg: kind == 'svg' ? librarySidebarSvg : null,
    text: kind == 'text' ? 'نص Geometry' : null,
    font: 'Tajawal',
    fontSize: 20,
    sourceJson: kind == 'raster'
        ? {
            rasterArtworkKey: {'bytes': rasterPng},
            imageElementKey: const ImageElement().toJson(),
          }
        : const {},
  );

  static Future<SelectedGeometryFixture> open(
    WidgetTester tester, {
    String locale = 'en',
    double width = 1360,
    ThemeMode theme = ThemeMode.light,
    double textScale = 1,
    String kind = 'svg',
    bool locked = false,
    bool visible = true,
    bool timing = false,
  }) async {
    final base = await LibrarySidebarFixture.open(
      tester,
      locale: locale,
      width: 1360,
      theme: theme,
      textScale: textScale,
    );
    final f = SelectedGeometryFixture(base);
    f.editor.load(
      DoodleProject(
        title: 'Temporary geometry QA',
        scenes: [
          Scene(
            id: 'geometry-scene',
            graphics: [
              graphic('svg', id: 'unrelated'),
              graphic(kind, locked: locked, visible: visible),
            ],
          ),
        ],
      ),
    );
    f.editor.select('selected');
    tester.view.physicalSize = Size(width, 900);
    await f.settle();
    if (width < 1100) {
      f.window.scaffoldKey.currentState.openEndDrawer();
      await f.settle();
    }
    await base.until(() => !f.editor.state.busy);
    await f.tab(timing ? LayerInspectorTab.timing : LayerInspectorTab.position);
    expect(f.field(timing ? 'Delay (s)' : 'Width'), findsOneWidget);
    return f;
  }

  Finder card(String id) =>
      find.byWidgetPredicate((w) => w is Card && w.key == ValueKey(id));
  Finder field(String label, {String id = 'selected'}) => find.descendant(
    of: find.descendant(
      of: find.byKey(ValueKey('layer-inspector-$id')),
      matching: find.byWidgetPredicate(
        (w) => w is NumericField && w.key == ValueKey(label),
      ),
    ),
    matching: find.byType(TextField),
  );
  TextField inputWidget(String label, {String id = 'selected'}) =>
      tester.widget<TextField>(field(label, id: id));
  Graphic value([String id = 'selected']) =>
      editor.state.scene.graphics.firstWhere((Graphic g) => g.id == id);
  Future<void> settle() => base.settle();
  Future<void> input(
    String label,
    String text, {
    String id = 'selected',
  }) async {
    await inspect(id);
    await tab(
      label == 'Delay (s)' || label == 'Duration (s)'
          ? LayerInspectorTab.timing
          : LayerInspectorTab.position,
    );
    await tester.ensureVisible(field(label, id: id));
    await tester.enterText(field(label, id: id), text);
    await settle();
  }

  Future<void> tab(LayerInspectorTab tab) async {
    final button = find.byType(SegmentedButton<LayerInspectorTab>);
    final current = tester.widget<SegmentedButton<LayerInspectorTab>>(button);
    if (current.selected.contains(tab)) return;
    final label = switch (tab) {
      LayerInspectorTab.timing => base.locale == 'ar' ? 'التوقيت' : 'Timing',
      LayerInspectorTab.position => base.locale == 'ar' ? 'الموضع' : 'Position',
      LayerInspectorTab.appearance =>
        base.locale == 'ar' ? 'المظهر' : 'Appearance',
    };
    final target = find.descendant(of: button, matching: find.text(label));
    await tester.ensureVisible(target);
    await base.tap(target);
  }

  Future<void> inspect(String id) async {
    if (editor.state.selection.length <= 1) return;
    if (find.byKey(ValueKey('layer-inspector-$id')).evaluate().isNotEmpty) {
      return;
    }
    final menu = find.byTooltip(
      base.locale == 'ar' ? 'فحص عنصر من التحديد' : 'Inspect one element',
    );
    await tester.ensureVisible(menu);
    await base.tap(menu);
    await base.tap(
      find.byWidgetPredicate(
        (w) => w is PopupMenuItem<String> && w.value == id,
      ),
    );
  }

  Future<void> blur() async {
    FocusManager.instance.primaryFocus?.unfocus();
    await settle();
  }
}

void main() {
  setUpAll(SelectedGeometryFixture.fonts);
  for (final config in [
    (kind: 'svg', locale: 'en', width: 1360.0, locked: false, visible: true),
    (kind: 'text', locale: 'ar', width: 800.0, locked: false, visible: true),
    (kind: 'raster', locale: 'en', width: 1360.0, locked: false, visible: true),
    (kind: 'raster', locale: 'ar', width: 800.0, locked: true, visible: false),
  ]) {
    testWidgets(
      'actual geometry values/history ${config.kind} ${config.locale} ${config.locked}',
      (tester) async {
        final f = await SelectedGeometryFixture.open(
          tester,
          kind: config.kind,
          locale: config.locale,
          width: config.width,
          locked: config.locked,
          visible: config.visible,
        );
        final original = f.editor.state.project;
        final unrelated = f.value('unrelated');
        for (final name in ['Width', 'Height', 'Rotation (°)', 'X', 'Y']) {
          expect(f.inputWidget(name).textDirection, TextDirection.ltr);
        }
        await f.input('Width', '240');
        expect(f.value().width, 240);
        expect(f.value().height, config.kind == 'raster' ? 120 : 60);
        await f.input('Height', '30');
        expect(f.value().height, 30);
        expect(f.value().width, config.kind == 'raster' ? 60 : 240);
        await f.input('Width', '-4');
        expect(f.value().width, 1);
        expect(f.value().height, config.kind == 'raster' ? .5 : 30);
        await f.input('Height', '0');
        expect(f.value().height, 1);
        expect(f.value().width, config.kind == 'raster' ? 2 : 1);
        await f.input('Rotation (°)', '-450');
        expect(f.value().rotation, closeTo(-450 * math.pi / 180, 1e-10));
        await f.input('X', '-123.5');
        await f.input('Y', '-67.25');
        expect(f.value().x, -123.5);
        expect(f.value().y, -67.25);
        expect(f.value().id, 'selected');
        expect(f.value().locked, config.locked);
        expect(f.value().visible, config.visible);
        expect(f.editor.state.selection, {'selected'});
        expect(f.value('unrelated'), same(unrelated));
        final changed = f.editor.state.project;
        await f.blur();
        f.editor.undo();
        expect(f.value().y, 24);
        expect(f.editor.state.selection, isEmpty);
        f.editor.redo();
        expect(f.editor.state.project, same(changed));
        for (var i = 0; i < 7; i++) {
          f.editor.undo();
        }
        expect(f.editor.state.project, same(original));
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final locale in ['en', 'ar']) {
    testWidgets('actual geometry finite draft focus keyboard $locale', (
      tester,
    ) async {
      final f = await SelectedGeometryFixture.open(tester, locale: locale);
      final initial = f.editor.state.project;
      await f.input('Width', '1e');
      final input = f.inputWidget('Width');
      expect(input.focusNode!.hasFocus, isTrue);
      for (final invalid in ['NaN', 'Infinity', '-Infinity', 'bad']) {
        await f.input('Width', invalid);
        expect(f.editor.state.project, same(initial));
        expect(f.inputWidget('Width').controller, same(input.controller));
      }
      await f.input('Width', '123.');
      expect(f.value().width, 123);
      input.controller!.selection = const TextSelection(
        baseOffset: 1,
        extentOffset: 3,
      );
      final selectedRange = input.controller!.selection;
      f.editor.updateGraphic(f.value('unrelated').copyWith(y: 99));
      await f.settle();
      expect(f.inputWidget('Width').controller, same(input.controller));
      expect(f.inputWidget('Width').focusNode, same(input.focusNode));
      expect(input.controller!.text, '123.');
      expect(input.controller!.selection, selectedRange);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await f.settle();
      expect(f.inputWidget('Height').focusNode!.hasFocus, isTrue);
      expect(input.controller!.text, '123');
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await f.settle();
      expect(input.focusNode!.hasFocus, isTrue);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await f.settle();
      expect(input.focusNode!.hasFocus, isFalse);
      f.editor.undo();
      await f.settle();
      expect(f.editor.state.selection, isEmpty);
      expect(f.field('Width'), findsNothing);
      f.editor.select('selected');
      await f.settle();
      expect(f.inputWidget('Width').controller!.text, '123');
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('actual multiple selection reorder and text cancel', (
    tester,
  ) async {
    final f = await SelectedGeometryFixture.open(tester, kind: 'text');
    f.editor.select('unrelated', additive: true);
    await f.settle();
    final list = find.byType(ReorderableListView);
    final scrollable = find
        .descendant(of: list, matching: find.byType(Scrollable))
        .first;
    await tester.scrollUntilVisible(
      f.card('unrelated'),
      160,
      scrollable: scrollable,
    );
    await f.settle();
    await f.inspect('unrelated');
    await f.tab(LayerInspectorTab.position);
    expect(f.field('Width', id: 'unrelated'), findsOneWidget);
    await f.input('X', '-10', id: 'unrelated');
    expect(f.value('unrelated').x, -10);
    expect(f.value().x, 12);
    expect(f.editor.state.selection, {'selected', 'unrelated'});
    await tester.scrollUntilVisible(
      f.card('selected'),
      -160,
      scrollable: scrollable,
    );
    await f.settle();
    await f.input('Width', '120.');
    final selectedController = f.inputWidget('Width').controller;
    f.editor.reorderGraphic(0, 1);
    await f.settle();
    expect(f.editor.state.scene.graphics.map((Graphic g) => g.id), [
      'selected',
      'unrelated',
    ]);
    expect(f.inputWidget('Width').controller, same(selectedController));
    await f.blur();
    final beforeDialog = f.editor.state.project;
    final edit = find.descendant(
      of: find.byKey(const ValueKey('layer-inspector-selected')),
      matching: find.text('Edit Text'),
    );
    await tester.ensureVisible(edit);
    await f.settle();
    expect(edit.hitTestable(), findsOneWidget);
    await f.base.tap(edit);
    expect(find.byType(TextEditorDialog), findsOneWidget);
    await f.base.tap(find.text('Cancel'));
    expect(f.editor.state.project, same(beforeDialog));
    f.editor.select(null);
    await f.settle();
    expect(
      find.byWidgetPredicate((w) => w is NumericField && w.label == 'Width'),
      findsNothing,
    );
    expect(
      find.byWidgetPredicate(
        (w) => w is NumericField && w.label == 'Delay (s)',
      ),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });
}
