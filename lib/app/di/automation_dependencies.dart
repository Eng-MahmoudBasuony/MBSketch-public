import '../../features/automation/data/endpoint_stub.dart'
    if (dart.library.io) '../../features/automation/data/endpoint_io.dart';
import '../../features/automation/presentation/connection_cubit.dart';
import '../../features/editor/domain/document/editor_cubit.dart';

ConnectionCubit? createEditorConnection(EditorCubit editor) =>
    supportsEditorMcp ? ConnectionCubit(editor, bindEditorMcp) : null;
