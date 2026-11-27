import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/application/editor_cubit.dart';
import 'package:mbsketch/domain/project.dart';
import 'package:mbsketch/engine/artwork.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('existing reorder moves a single locked/hidden row and preserves grouping', () async {
    final art = ArtworkStore();
    final a = Graphic(id: 'a', groupId: 'g', locked: true);
    final b = Graphic(id: 'b', groupId: 'g', visible: false);
    final c = Graphic(id: 'c');
    final editor = EditorCubit(art, project: DoodleProject(scenes: [Scene(graphics: [a,b,c])]));
    editor.select(a.id);
    expect(editor.state.selection, {'a','b'});
    editor.reorderGraphic(0,2);
    expect(editor.state.scene.graphics.map((g)=>g.id), ['b','c','a']);
    expect(editor.state.scene.graphics.last, same(a));
    editor.undo();
    expect(editor.state.scene.graphics.map((g)=>g.id), ['a','b','c']);
    editor.redo();
    expect(editor.state.scene.graphics.map((g)=>g.id), ['b','c','a']);
    editor.selectAll();
    expect(editor.state.selection, {'c'});
    await editor.close();
    await art.dispose();
  });
}
