import 'dart:convert';

import 'package:mcp_dart/mcp_dart.dart';

import '../domain/editor_grant.dart';
import '../domain/editor_edits.dart';
import 'tool_response.dart';

void registerDrawingTools(McpServer server, EditorGrant grant) {
  final id = JsonSchema.string();
  void register(
    String name,
    String description, {
    Map<String, JsonSchema> fields = const {},
    bool write = false,
    List<String> optional = const [],
  }) {
    if (write && grant.access == EditAccess.readOnly) return;
    final properties = {'snapshotId': id, 'graphicId': id, ...fields};
    final required = properties.keys
        .where((key) => !optional.contains(key))
        .toList();
    server.registerTool(
      name,
      description: description,
      annotations: ToolAnnotations(
        readOnlyHint: !write,
        destructiveHint: write,
        openWorldHint: false,
      ),
      inputSchema: JsonSchema.object(
        properties: properties,
        required: required,
        additionalProperties: false,
      ),
      callback: (args, extra) async {
        final snapshot = args['snapshotId'], graphic = args['graphicId'];
        if (snapshot is! String ||
            graphic is! String ||
            args.keys.any((k) => !properties.containsKey(k)) ||
            !required.every(args.containsKey)) {
          return invalidArguments();
        }
        try {
          if (name == 'preview_drawing') {
            final p = args['progress'];
            if (p is! num ||
                (args.containsKey('proposalId') &&
                    args['proposalId'] is! String)) {
              return invalidArguments();
            }
            final result = await grant.drawingFrame(
              snapshot,
              graphic,
              p.toDouble(),
              args['proposalId'] as String?,
              cancelled: () => extra.signal.aborted,
            );
            final info = {
              'timeSeconds': result.seconds,
              'progress': p,
              'graphicId': graphic,
            };
            return CallToolResult(
              structuredContent: info,
              content: [
                TextContent(text: jsonEncode(info)),
                ImageContent(
                  data: base64Encode(result.frame.png),
                  mimeType: 'image/png',
                ),
              ],
            );
          }
          final result = write
              ? await grant.changeDrawing(
                  snapshot,
                  graphic,
                  name,
                  args,
                  cancelled: () => extra.signal.aborted,
                )
              : grant.inspectDrawing(snapshot, graphic, name);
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
            content: [TextContent(text: 'DRAWING_FAILED')],
          );
        }
      },
    );
  }

  register('get_drawing_style', 'Inspect project hand and layer ink.');
  register(
    'get_strokes',
    'List signed contour IDs, start, end and length in reveal order.',
  );
  register('validate_drawing', 'Check route support and compare pen travel.');
  register(
    'preview_drawing',
    'Render the active scene at layer progress 0–1, optionally for a pending edit.',
    fields: {
      'progress': JsonSchema.number(minimum: 0, maximum: 1),
      'proposalId': id,
    },
    optional: ['proposalId'],
  );
  register(
    'set_drawing_style',
    'Apply a solid outline preset to one layer. Optionally optimize travel.',
    write: true,
    fields: {'style': id, 'optimize': JsonSchema.boolean()},
    optional: ['optimize'],
  );
  register(
    'set_pen_style',
    'Set solid outlines on one graphic to #RRGGBB and width 1–12.',
    write: true,
    fields: {'color': id, 'width': JsonSchema.number(minimum: 1, maximum: 12)},
  );
  register(
    'set_hand_style',
    'Change the project-wide hand. Use graphicId for preview timing.',
    write: true,
    fields: {'hand': JsonSchema.integer()},
  );
  register(
    'reorder_strokes',
    'Supply every signed contour ID exactly once.',
    write: true,
    fields: {
      'order': JsonSchema.array(
        items: JsonSchema.integer(),
        minItems: 1,
        maxItems: 256,
      ),
    },
  );
  register(
    'reverse_stroke',
    'Reverse the contour identified by its positive source ID.',
    write: true,
    fields: {'strokeId': JsonSchema.integer(minimum: 1, maximum: 256)},
  );
  register(
    'optimize_strokes',
    'Reduce pen-up travel without changing the settled artwork.',
    write: true,
  );
}
