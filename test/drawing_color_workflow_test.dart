import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/drawing/domain/sessions/drawing_cubit.dart';
import 'package:mbsketch/features/drawing/domain/drawing_geometry.dart';
import 'package:mbsketch/features/drawing/domain/drawing_stroke.dart';
import 'package:mbsketch/features/drawing/presentation/drawing_canvas/widgets/drawing_toolbar.dart';
import 'package:mbsketch/features/drawing/domain/editable_drawing.dart';
import 'package:mbsketch/features/drawing/presentation/element_editor/drawing_element_editor.dart';
import 'package:mbsketch/features/drawing/presentation/drawing_palette/widgets/drawing_color_picker.dart';

void main() {
  testWidgets(
    'colors remain available before choosing, in picker and after finish',
    (tester) async {
      final drawing = DrawingCubit();
      final colors = <int>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DrawingToolbar(cubit: drawing, onColorChanged: colors.add),
          ),
        ),
      );
      for (final picker in [false, true, false]) {
        drawing.setPickerOpen(picker);
        await tester.pump();
        expect(find.byTooltip('Custom color'), findsOneWidget);
        await tester.tap(find.byTooltip('Drawing color #1565c0'));
        await tester.pump();
        expect(drawing.state.style.color, 0xff1565c0);
        drawing.configure(const DrawingStyle());
        await tester.pump();
      }
      expect(colors, [0xff1565c0, 0xff1565c0, 0xff1565c0]);
      await tester.pumpWidget(const SizedBox());
      await drawing.close();
    },
  );
  testWidgets('every pen tool offers a cancellable local width draft', (
    tester,
  ) async {
    for (final tool in DrawingTool.values.where(
      (t) => t != DrawingTool.select,
    )) {
      final graphic = DrawingGeometry.graphic(
        DrawingStroke(
          tool: tool,
          style: const DrawingStyle(width: 4),
          points: const [Offset(20, 30), Offset(170, 110)],
        ),
        name: tool.name,
      );
      Graphic? result;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await showDrawingElementEditor(context, graphic);
              },
              child: const Text('Open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      final slider = find.byType(Slider).first;
      tester.widget<Slider>(slider).onChanged!(10);
      await tester.pump();
      await tester.ensureVisible(find.byTooltip('#D32F2F'));
      await tester.tap(find.byTooltip('#D32F2F'));
      await tester.pump();
      expect(DrawingGeometry.styleOf(graphic)!.color, 0xff1565c0);
      expect(DrawingGeometry.styleOf(graphic)!.width, 4);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(result, isNull);
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      tester.widget<Slider>(find.byType(Slider).first).onChanged!(10);
      await tester.pump();
      await tester.ensureVisible(find.text('Custom color'));
      await tester.tap(find.text('Custom color'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byType(DrawingColorPicker),
          matching: find.byType(TextField),
        ),
        '8647C9',
      );
      await tester.tap(
        find.descendant(
          of: find.byType(DrawingColorPicker),
          matching: find.text('Apply'),
        ),
      );
      await tester.pumpAndSettle();
      expect(result, isNull);
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      expect(DrawingGeometry.styleOf(result!)!.color, 0xff8647c9);
      expect(
        DrawingGeometry.styleOf(Graphic.fromJson(result!.toJson()))!.color,
        0xff8647c9,
      );
      expect(DrawingGeometry.styleOf(result!)!.width, 10);
      expect(result!.rect, graphic.rect);
      expect(result!.id, graphic.id);
      if (EditableDrawing.of(graphic) != null) {
        expect(EditableDrawing.of(result!)!.stroke.style.width, 10);
      }
      expect(
        DrawingGeometry.styleOf(Graphic.fromJson(result!.toJson()))!.width,
        10,
      );
      expect(tester.takeException(), isNull);
    }
  });
  test('recolor preserves all drawing geometry, descriptors, protected artwork and undo', () async {
    final store = ArtworkStore();
    final graphics = [
      for (final tool in DrawingTool.values.where(
        (t) => t != DrawingTool.select,
      ))
        DrawingGeometry.graphic(
          DrawingStroke(
            tool: tool,
            style: const DrawingStyle(width: 4),
            points: const [Offset(20, 30), Offset(170, 110)],
          ),
          name: tool.name,
        ),
    ];
    final locked = graphics.first.copyWith(id: 'locked', locked: true);
    expect(DrawingGeometry.withWidth(locked, 10), same(locked));
    expect(
      DrawingGeometry.withWidth(graphics.first, double.nan),
      same(graphics.first),
    );
    expect(DrawingGeometry.withWidth(graphics.first, 4), same(graphics.first));
    final imported = Graphic(
      id: 'imported',
      svg: '<svg width="200" height="150"><path d="M0 0L100 100" stroke="#202020"/></svg>',
    );
    expect(DrawingGeometry.canEditStyle(imported), false);
    expect(DrawingGeometry.withWidth(imported, 10), same(imported));
    final editor = EditorCubit(
      store,
      project: DoodleProject(
        scenes: [
          Scene(graphics: [...graphics, locked, imported]),
        ],
      ),
    );
    editor.selectAll();
    final original = editor.state.project;
    editor.recolorDrawingSelection(0xff8647c9);
    await editor.rebuild();
    expect(editor.state.error, isNull);
    for (var i = 0; i < graphics.length; i++) {
      final before = graphics[i], after = editor.state.scene.graphics[i];
      expect(
        after.svg,
        before.svg!.replaceFirst(
          RegExp(r'stroke="#[0-9a-f]{6}"'),
          'stroke="#8647c9"',
        ),
      );
      expect(after.id, before.id);
      expect(
        [
          after.x,
          after.y,
          after.width,
          after.height,
          after.rotation,
          after.duration,
        ],
        [
          before.x,
          before.y,
          before.width,
          before.height,
          before.rotation,
          before.duration,
        ],
      );
      if (EditableDrawing.of(before) != null) {
        expect(EditableDrawing.of(after)!.stroke.style.color, 0xff8647c9);
      }
      expect(Graphic.fromJson(after.toJson()).svg, after.svg);
    }
    expect(editor.state.scene.graphics[graphics.length], same(locked));
    expect(editor.state.scene.graphics.last, same(imported));
    editor.undo();
    expect(editor.state.project, same(original));
    await editor.close();
    await store.dispose();
  });
}
