import 'package:mcp_dart/mcp_dart.dart';

import '../domain/editor_edits.dart';
import '../domain/editor_grant.dart';
import 'tool_response.dart';

void registerEditTools(McpServer server, EditorGrant grant) {
  for (final status in [false, true]) {
    final fields = status
        ? {'proposalId': JsonSchema.string()}
        : {
            'snapshotId': JsonSchema.string(),
            'graphicId': JsonSchema.string(),
            'durationSeconds': JsonSchema.number(minimum: .05, maximum: 60),
          };
    server.registerTool(
      status ? 'get_edit_status' : 'set_graphic_duration',
      description: status ? 'Read the most recent proposal status.' : 'Set one visible unlocked independent layer duration in the active scene. Ask mode requires approval in MBSketch. Full applies immediately.',
      annotations: ToolAnnotations(
        readOnlyHint: status,
        destructiveHint: !status,
        openWorldHint: false,
      ),
      inputSchema: JsonSchema.object(
        properties: fields,
        required: fields.keys.toList(),
        additionalProperties: false,
      ),
      callback: (args, extra) async {
        if (args.length != fields.length ||
            !fields.keys.every(args.containsKey)) {
          return invalidArguments();
        }
        try {
          if (status && args['proposalId'] is String) {
            return CallToolResult.fromStructuredContent(
              grant.edits.status(args['proposalId'] as String),
            );
          }
          if (status ||
              args['snapshotId'] is! String ||
              args['graphicId'] is! String ||
              args['durationSeconds'] is! num) {
            return invalidArguments();
          }
          final result = await grant.changeDuration(
            args['snapshotId'] as String,
            args['graphicId'] as String,
            (args['durationSeconds'] as num).toDouble(),
            cancelled: () => extra.signal.aborted,
          );
          return CallToolResult.fromStructuredContent(result);
        } on ReadFailure catch (e) {
          return readError(e);
        } on EditFailure catch (e) {
          return CallToolResult(
            isError: true,
            content: [TextContent(text: e.code)],
          );
        } catch (_) {
          return CallToolResult(
            isError: true,
            content: [TextContent(text: 'EDIT_FAILED')],
          );
        }
      },
    );
  }
}
