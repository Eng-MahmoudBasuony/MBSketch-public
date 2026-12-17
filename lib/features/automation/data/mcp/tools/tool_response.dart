import 'dart:convert';

import 'package:mcp_dart/mcp_dart.dart';

import '../../../domain/editor_grant.dart';

CallToolResult invalidArguments() => toolError('INVALID_ARGUMENTS');

CallToolResult readError(ReadFailure reason) => toolError(switch (reason) {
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

CallToolResult toolError(String message) =>
    CallToolResult(isError: true, content: [TextContent(text: message)]);

CallToolResult pngResponse(Map<String, dynamic> info, List<int> png) =>
    CallToolResult(
      structuredContent: info,
      content: [
        TextContent(text: jsonEncode(info)),
        ImageContent(data: base64Encode(png), mimeType: 'image/png'),
      ],
    );
