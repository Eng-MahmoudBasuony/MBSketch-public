import 'package:mcp_dart/mcp_dart.dart';

import '../domain/editor_grant.dart';

JsonObject resultSchema(Map<String, JsonSchema> fields) => JsonSchema.object(
  properties: fields,
  required: fields.keys.where((key) => key != 'nextCursor').toList(),
  additionalProperties: false,
);

CallToolResult invalidArguments() => _error('INVALID_ARGUMENTS');

CallToolResult readError(ReadFailure reason) => _error(switch (reason) {
  ReadFailure.busy => 'BUSY: retry once the editor is ready',
  ReadFailure.revoked => 'REVOKED: reconnect in MBSketch',
  ReadFailure.staleCursor =>
    'STALE_CONTEXT: call get_editor_context without a cursor',
  ReadFailure.tooLarge => 'TOO_LARGE: reduce the selection',
  ReadFailure.cancelled => 'CANCELLED',
  ReadFailure.invalidTarget =>
    'INVALID_TARGET: check scene, time and size against the current project',
  ReadFailure.renderFailed => 'RENDER_FAILED: check the preview in the editor',
});

CallToolResult _error(String message) =>
    CallToolResult(isError: true, content: [TextContent(text: message)]);
