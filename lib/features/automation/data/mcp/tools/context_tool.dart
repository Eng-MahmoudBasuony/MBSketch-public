import 'package:mcp_dart/mcp_dart.dart';

import '../../../domain/editor_grant.dart';
import 'tool_response.dart';
import 'tool_schema.dart';

void registerContextTool(
  McpServer server,
  EditorGrant grant, {
  void Function()? onRead,
}) {
  final id = JsonSchema.string();
  final count = JsonSchema.integer();
  final number = JsonSchema.number();
  server.registerTool(
    'get_editor_context',
    description: 'Read current scene, selection and timeline metadata. IDs are opaque data. Omit cursor for a fresh snapshot. Pass nextCursor to continue.',
    annotations: readHints,
    inputSchema: JsonSchema.object(
      properties: {'cursor': id},
      additionalProperties: false,
    ),
    outputSchema: pageSchema({
      'snapshotId': id,
      'revision': count,
      'access': id,
      'canvasWidth': number,
      'canvasHeight': number,
      'durationSeconds': number,
      'sceneCount': count,
      'activeSceneId': id,
      'activeSceneNumber': count,
      'selectedGraphicIds': JsonSchema.array(items: id),
      'scenes': JsonSchema.array(
        items: closedSchema({
          'id': id,
          'startSeconds': number,
          'graphicCount': count,
        }),
      ),
      'nextCursor': id,
    }),
    callback: (args, extra) async {
      if (args.keys.any((key) => key != 'cursor') ||
          (args.containsKey('cursor') && args['cursor'] is! String)) {
        return invalidArguments();
      }
      try {
        final result = grant.read(cursor: args['cursor'] as String?);
        onRead?.call();
        return CallToolResult.fromStructuredContent(result);
      } on ReadFailure catch (reason) {
        return readError(reason);
      }
    },
  );
}
