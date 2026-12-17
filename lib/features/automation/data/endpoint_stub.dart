import '../domain/editor_grant.dart';

bool get supportsEditorMcp => false;
Future<EditorEndpoint> bindEditorMcp(EditorGrant grant) =>
    Future.error(UnsupportedError('macOS only'));
