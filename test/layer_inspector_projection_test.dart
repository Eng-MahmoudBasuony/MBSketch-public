import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/features/layers/presentation/layer_panel/layer_inspector_projection.dart';

void main() {
  test('projection keeps source order, only inspects selected members and reuses layout-only input', () {
    final a = Graphic(id: 'a'), b = Graphic(id: 'b'), c = Graphic(id: 'c');
    final state = EditorState(
      project: DoodleProject(
        scenes: [
          Scene(graphics: [a, b, c]),
        ],
      ),
      selection: {'c', 'a'},
    );
    final projection = LayerInspectorProjection()..prepare(state, null);
    expect(projection.selected, [a, c]);
    expect(projection.graphic, isNull);
    expect(() => projection.selected.add(b), throwsUnsupportedError);
    final selection = projection.selected;
    projection.prepare(state.copyWith(busy: true, revision: 1), null);
    expect(projection.selected, same(selection));
    projection.prepare(state, 'c');
    expect(projection.graphic, same(c));
    expect(projection.selected, same(selection));
    projection.prepare(state, 'b');
    expect(projection.graphic, isNull);
    projection.prepare(state.copyWith(selection: {'a'}), 'c');
    expect(projection.graphic, same(a));
  });
}
