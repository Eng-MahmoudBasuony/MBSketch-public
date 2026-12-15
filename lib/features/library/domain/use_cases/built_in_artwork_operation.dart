import '../../../../core/document/domain/project.dart';
import '../../../editor/domain/document/editor_cubit.dart';

/// Matches template insertion: prepare original content, then use the editor
/// current at completion through its existing placement/history command.
class BuiltInArtworkOperation {
  const BuiltInArtworkOperation(this.editor, {required this.read});
  final EditorCubit editor;
  final Future<Graphic> Function(Map<String, dynamic>) read;

  Future<void> run(Map<String, dynamic> item) async {
    if (editor.isClosed) return;
    final graphic = await read(item);
    if (editor.isClosed) return;
    editor.add(graphic);
  }
}
