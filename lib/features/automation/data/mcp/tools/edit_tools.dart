import 'package:mcp_dart/mcp_dart.dart';

import '../../../domain/editor_edits.dart';
import '../../../domain/editor_grant.dart';
import 'tool_response.dart';
import 'tool_schema.dart';

void registerEditTools(McpServer server, EditorGrant grant) {
  server.registerTool(
    'set_graphic_duration',
    description: 'Set the drawing duration of one visible unlocked independent layer in the active scene. Use a fresh snapshot and respect the selection. Ask mode requires approval in MBSketch. Full applies immediately.',
    annotations: writeHints,
    inputSchema: closedSchema({
      'snapshotId': JsonSchema.string(),
      'graphicId': JsonSchema.string(),
      'durationSeconds': JsonSchema.number(minimum: .05, maximum: 60),
    }),
    callback: (args, extra) async {
      final snapshot = args['snapshotId'],
          graphic = args['graphicId'],
          seconds = args['durationSeconds'];
      if (args.length != 3 ||
          snapshot is! String ||
          graphic is! String ||
          seconds is! num) {
        return invalidArguments();
      }
      try {
        final result = await grant.changeDuration(
          snapshot,
          graphic,
          seconds.toDouble(),
          cancelled: () => extra.signal.aborted,
        );
        return CallToolResult.fromStructuredContent(result);
      } on ReadFailure catch (e) {
        return readError(e);
      } on EditFailure catch (e) {
        return toolError(e.code);
      } catch (_) {
        return toolError('EDIT_FAILED');
      }
    },
  );
  server.registerTool(
    'get_edit_status',
    description: 'Read the most recent proposal status.',
    annotations: readHints,
    inputSchema: closedSchema({'proposalId': JsonSchema.string()}),
    callback: (args, extra) async {
      final id = args['proposalId'];
      if (args.length != 1 || id is! String) return invalidArguments();
      try {
        return CallToolResult.fromStructuredContent(grant.edits.status(id));
      } on EditFailure catch (e) {
        return toolError(e.code);
      } catch (_) {
        return toolError('EDIT_FAILED');
      }
    },
  );
}
