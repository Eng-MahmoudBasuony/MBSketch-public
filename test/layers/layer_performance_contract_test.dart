import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/layers/presentation/layer_move/layer_move_cubit.dart';
import 'package:mbsketch/features/layers/presentation/layer_panel/layer_panel_cubit.dart';
import 'package:mbsketch/features/layers/domain/layer_operations.dart';
import 'package:mbsketch/features/layers/presentation/layer_panel/widgets/layer_artwork_preview.dart';
import 'package:mbsketch/features/layers/presentation/layer_panel/layer_reveal_intent.dart';
import 'package:mbsketch/features/layers/presentation/layer_panel/widgets/layer_header.dart';
import 'package:mbsketch/features/library/presentation/library_manager/widgets/library_catalog_grid.dart';
import 'package:mbsketch/features/timeline_view/presentation/timeline/timeline_panel.dart';

import '../selected_geometry_workflow_test.dart' show SelectedGeometryFixture;

void main() {
  setUpAll(SelectedGeometryFixture.fonts);
  testWidgets('selection retains unrelated library, timeline and row content', (
    tester,
  ) async {
    final f = await SelectedGeometryFixture.open(tester);
    final library = tester.widget<LibraryCatalogGrid>(
      find.byType(LibraryCatalogGrid),
    );
    final timeline = tester.widget<TimelinePanel>(find.byType(TimelinePanel));
    final row = find.byWidgetPredicate(
      (w) => w is LayerHeader && w.graphic.id == 'unrelated',
    );
    final header = tester.widget<LayerHeader>(row);
    f.editor.select('unrelated');
    await f.settle();
    expect(
      tester.widget<LibraryCatalogGrid>(find.byType(LibraryCatalogGrid)),
      same(library),
    );
    expect(
      tester.widget<TimelinePanel>(find.byType(TimelinePanel)),
      same(timeline),
    );
    expect(tester.widget<LayerHeader>(row), same(header));
    expect(tester.takeException(), isNull);
  });
  test('unchanged selection and navigation emit no work', () async {
    final art = ArtworkStore();
    final editor = EditorCubit(
      art,
      project: DoodleProject(
        scenes: [
          Scene(
            graphics: [
              Graphic(id: 'a'),
              Graphic(id: 'b'),
            ],
          ),
        ],
      ),
    );
    final reveal = LayerRevealIntent();
    final panel = LayerPanelCubit(editor, reveal);
    editor.select('a');
    final selected = editor.state;
    final changes = <EditorState>[];
    final navigation = <LayerPanelState>[];
    final subscription = editor.stream.listen(changes.add);
    final panelSubscription = panel.stream.listen(navigation.add);
    editor.select('a');
    editor.selectGraphics({'a'});
    panel.tab(LayerInspectorTab.timing);
    panel.search('');
    panel.inspect(null);
    panel.filter(false);
    await Future<void>.delayed(Duration.zero);
    expect(changes, isEmpty);
    expect(navigation, isEmpty);
    expect(editor.state, same(selected));
    expect(selected.copyWith(busy: true).selection, same(selected.selection));
    editor.select('a', additive: true);
    expect(editor.state.selection, isEmpty);
    editor.select('b');
    expect(editor.state.selection, {'b'});
    expect(editor.canUndo, isFalse);
    await subscription.cancel();
    await panelSubscription.cancel();
    await panel.close();
    await editor.close();
    reveal.dispose();
    await art.dispose();
  });

  test('move draft prepares one immutable result per actual choice', () async {
    final art = ArtworkStore();
    final editor = EditorCubit(
      art,
      project: DoodleProject(
        scenes: [
          Scene(graphics: [for (var i = 0; i < 8; i++) Graphic(id: '$i')]),
        ],
      ),
    );
    editor.selectGraphics({'1', '3'});
    final draft = LayerMoveCubit(editor);
    draft.choose(LayerPlacement.before, reference: '6');
    final result = draft.result;
    expect(result, ['0', '2', '4', '5', '1', '3', '6', '7']);
    expect(draft.result, same(result));
    draft.choose(LayerPlacement.before, reference: '6');
    expect(draft.result, same(result));
    draft.choose(LayerPlacement.after, reference: '6');
    expect(draft.result, ['0', '2', '4', '5', '6', '1', '3', '7']);
    expect(() => result!.add('bad'), throwsUnsupportedError);
    expect(editor.canUndo, isFalse);
    await draft.close();
    await editor.close();
    await art.dispose();
  });

  testWidgets(
    'artwork preview borrows cached Future without serializing keys',
    (tester) async {
      final art = _PreviewStore();
      final g = Graphic(id: 'a', text: 'Text', fontData: 'embedded font');
      Future<void> show(Graphic value) async {
        await tester.pumpWidget(
          MaterialApp(
            home: LayerArtworkPreview(graphic: value, artworks: art),
          ),
        );
        await tester.pumpAndSettle();
      }

      await show(g);
      await show(g);
      await show(g.copyWith(delay: 2, width: 99));
      expect(art.keyCalls, 0);
      expect(art.loads, 2);
      expect(
        tester
            .widget<FutureBuilder<Artwork>>(find.byType(FutureBuilder<Artwork>))
            .future,
        same(art.future),
      );
      await tester.pumpWidget(const SizedBox());
      expect(art.isDisposed, isFalse);
      await art.dispose();
      art.recorded.dispose();
    },
  );
}

class _PreviewStore extends ArtworkStore {
  final picture = ui.PictureRecorder();
  late final ui.Picture recorded = (() {
    ui.Canvas(picture);
    return picture.endRecording();
  })();
  late final future = Future.value(
    Artwork(recorded, const ui.Size(10, 10), [], []),
  );
  int keyCalls = 0, loads = 0;
  @override
  String key(Graphic g) {
    keyCalls++;
    return super.key(g);
  }

  @override
  Future<Artwork> load(Graphic g) {
    loads++;
    return future;
  }
}
