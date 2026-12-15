import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/drawing_order/domain/drawing_order_context.dart';
import 'package:mbsketch/features/drawing_order/presentation/order_editor/drawing_order_cubit.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('draft context borrows original immutable state and stream', () async {
    final art = ArtworkStore();
    final editor = EditorCubit(art);
    final DrawingOrderContext context = editor;
    expect(context.orderScene, same(editor.state.scene));
    expect(context.orderSelection, same(editor.state.selection));
    // Bloc exposes a new broadcast view on each accessor; compare delivered
    // state objects rather than requiring wrapper identity.
    final fromContext = <Object?>[], fromEditor = <Object?>[];
    final a = context.orderChanges.listen(fromContext.add);
    final b = editor.stream.listen(fromEditor.add);
    editor.selectAll();
    await Future<void>.delayed(Duration.zero);
    expect(context.orderChanges.isBroadcast, true);
    expect(fromContext.single, same(fromEditor.single));
    await a.cancel();
    await b.cancel();
    final epoch = context.documentEpoch;
    editor.load(DoodleProject());
    expect(context.documentEpoch, epoch + 1);
    await editor.close();
    expect(context.isClosed, true);
    await art.dispose();
  });
  for (final transition in ['scene', 'order']) {
    test(
      'observed $transition transition stays stale after synchronous restoration',
      () async {
        final art = ArtworkStore();
        final editor = EditorCubit(
          art,
          project: DoodleProject(
            scenes: [
              Scene(
                id: 'a',
                graphics: [
                  Graphic(id: 'one'),
                  Graphic(id: 'two'),
                ],
              ),
              Scene(id: 'b'),
            ],
          ),
        );
        final draft = DrawingOrderCubit(editor);
        draft.begin(DrawingOrderScope.scene);
        if (transition == 'scene') {
          editor.selectScene(1);
          editor.selectScene(0);
        } else {
          editor.reorderGraphic(0, 1);
          editor.undo();
        }
        await Future<void>.delayed(Duration.zero);
        expect(draft.state.stale, true);
        await draft.close();
        await editor.close();
        await art.dispose();
      },
    );
  }
  test('events emitted before begin cannot invalidate the new restored-scene draft', () async {
    final art = ArtworkStore();
    final editor = EditorCubit(
      art,
      project: DoodleProject(
        scenes: [
          Scene(
            id: 'a',
            graphics: [
              Graphic(id: 'one'),
              Graphic(id: 'two'),
            ],
          ),
          Scene(id: 'b'),
        ],
      ),
    );
    final draft = DrawingOrderCubit(editor);
    draft.begin(DrawingOrderScope.scene);
    editor.selectScene(1);
    editor.selectScene(0);
    draft.begin(DrawingOrderScope.scene);
    await Future<void>.delayed(Duration.zero);
    expect(draft.state.active, true);
    expect(draft.state.stale, false);
    editor.reorderGraphic(0, 1);
    editor.undo();
    draft.begin(DrawingOrderScope.scene);
    await Future<void>.delayed(Duration.zero);
    expect(draft.state.active, true);
    await draft.close();
    await editor.close();
    await art.dispose();
  });
}
