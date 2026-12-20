import 'package:mcp_dart/mcp_dart.dart';

import '../../../domain/editor_edits.dart';
import '../../../domain/editor_grant.dart';
import '../../production/video_export_job.dart';
import 'tool_response.dart';
import 'tool_schema.dart';

void registerVideoExport(McpServer server, EditorGrant grant) {
  final fields = {
    'proposalId': JsonSchema.string(minLength: 1),
    'title': JsonSchema.string(),
    'width': JsonSchema.integer(minimum: 1),
    'height': JsonSchema.integer(minimum: 1),
    'fps': JsonSchema.number(minimum: 0),
    'duration': JsonSchema.number(minimum: 0),
    'percent': JsonSchema.integer(minimum: 0, maximum: 100),
    'status': JsonSchema.string(
      enumValues: ['running', 'cancelling', 'cancelled', 'completed', 'failed'],
    ),
  };
  final status = closedSchema(fields);
  final result = closedSchema({
    ...fields,
    for (final name in ['video', 'project', 'script'])
      name: JsonSchema.string(minLength: 1),
  });
  void register(String name, ExportAction action, String description) {
    final read = action == ExportAction.status || action == ExportAction.result;
    server.registerTool(
      name,
      description: 'Full access only. $description',
      annotations: read ? readHints : writeHints,
      outputSchema: switch (action) {
        ExportAction.status || ExportAction.cancel => status,
        ExportAction.result => result,
        ExportAction.start => null,
      },
      inputSchema: closedSchema({'proposalId': JsonSchema.string()}),
      callback: (args, extra) async {
        final id = args['proposalId'];
        if (id is! String ||
            id.isEmpty ||
            args.length != 1 ||
            extra.signal.aborted) {
          return invalidArguments();
        }
        try {
          return CallToolResult.fromStructuredContent(
            VideoExportJob.request(grant, id, action),
          );
        } on EditFailure catch (e) {
          return toolError(e.code);
        } on ReadFailure catch (e) {
          return readError(e);
        }
      },
    );
  }

  register(
    'export_video',
    ExportAction.start,
    'Start an MP4, editable project and script export for the latest unchanged narrated create_video proposal. Repeating with the same proposalId returns progress and final paths. Poll get_export_status every two seconds until completed, failed or cancelled.',
  );
  register(
    'get_export_status',
    ExportAction.status,
    'Read progress without starting an export.',
  );
  register(
    'get_export_result',
    ExportAction.result,
    'Read local output paths for a completed export.',
  );
  register(
    'cancel_export',
    ExportAction.cancel,
    'Cancel a running export. Check status until terminal. Finished files are preserved.',
  );
}
