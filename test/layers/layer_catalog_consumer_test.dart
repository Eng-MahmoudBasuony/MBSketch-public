import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/layers/presentation/layer_panel/layers_workspace.dart';
import 'package:mbsketch/features/layers/presentation/layer_panel/widgets/layer_selection_row.dart';
import 'package:mbsketch/features/layers/presentation/layer_panel/widgets/revealable_layer_list.dart';

import '../selected_geometry_workflow_test.dart' show SelectedGeometryFixture;

void main() {
  setUpAll(SelectedGeometryFixture.fonts);

  testWidgets(
    'catalog preserves rows across inspector navigation and selection',
    (tester) async {
      final f = await SelectedGeometryFixture.open(tester);
      final list = tester.widget<RevealableLayerList>(
        find.byType(RevealableLayerList),
      );
      final ids = list.ids;
      final original = f.editor.state.project;
      f.editor.select('unrelated');
      await f.settle();
      expect(
        tester.widget<RevealableLayerList>(find.byType(RevealableLayerList)),
        same(list),
      );
      expect(
        tester
            .widget<RevealableLayerList>(find.byType(RevealableLayerList))
            .ids,
        same(ids),
      );
      expect(f.editor.state.project, same(original));
      expect(f.editor.canUndo, isFalse);
    },
  );

  testWidgets(
    'catalog invalidates artwork names without changing source order',
    (tester) async {
      final f = await SelectedGeometryFixture.open(tester);
      final workspace = tester.widget<LayersWorkspace>(
        find.byType(LayersWorkspace),
      );
      final panel = workspace.panel;
      final source = f.editor.state.scene.graphics.map((g) => g.id).toList();
      panel.search('RENAMED');
      await f.settle();
      expect(
        tester
            .widget<RevealableLayerList>(find.byType(RevealableLayerList))
            .ids,
        isEmpty,
      );
      final g = f.editor.state.scene.graphics.firstWhere(
        (g) => g.id == 'unrelated',
      );
      f.editor.updateGraphic(g.copyWith(name: 'renamed عنصر'));
      await f.settle();
      expect(
        tester
            .widget<RevealableLayerList>(find.byType(RevealableLayerList))
            .ids,
        ['unrelated'],
      );
      expect(
        tester
            .widget<LayerSelectionRow>(find.byType(LayerSelectionRow))
            .graphic
            .name,
        'renamed عنصر',
      );
      expect(f.editor.state.scene.graphics.map((g) => g.id), source);
      f.editor.undo();
      await f.settle();
      expect(
        tester
            .widget<RevealableLayerList>(find.byType(RevealableLayerList))
            .ids,
        isEmpty,
      );
      panel.search('');
      await f.settle();
      expect(
        tester
            .widget<RevealableLayerList>(find.byType(RevealableLayerList))
            .ids,
        source.reversed,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
