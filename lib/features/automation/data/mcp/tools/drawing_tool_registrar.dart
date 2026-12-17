import 'package:mcp_dart/mcp_dart.dart';

import '../../../domain/drawing_style.dart' show EditFailure;
import '../../../domain/editor_grant.dart';
import 'tool_response.dart';
import 'tool_schema.dart';

final class DrawingToolRegistrar {
  DrawingToolRegistrar(this.server, this.grant);
  final McpServer server;
  final EditorGrant grant;

  final id = JsonSchema.string();
  void register(
    String name,
    String description, {
    Map<String, JsonSchema> fields = const {},
    bool write = false,
    List<String> optional = const [],
  }) {
    final properties = {'snapshotId': id, 'graphicId': id, ...fields};
    final required = properties.keys
        .where((key) => !optional.contains(key))
        .toList();
    server.registerTool(
      name,
      description: description,
      annotations: write ? writeHints : readHints,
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
            return await _preview(
              snapshot,
              graphic,
              args,
              () => extra.signal.aborted,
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
          return toolError(e.code);
        } catch (_) {
          return toolError('DRAWING_FAILED');
        }
      },
    );
  }

  Future<CallToolResult> _preview(
    String snapshot,
    String graphic,
    Map<String, dynamic> args,
    bool Function() cancelled,
  ) async {
    final p = args['progress'];
    if (p is! num ||
        (args.containsKey('proposalId') && args['proposalId'] is! String)) {
      return invalidArguments();
    }
    final result = await grant.drawingFrame(
      snapshot,
      graphic,
      p.toDouble(),
      args['proposalId'] as String?,
      cancelled: cancelled,
    );
    final info = {
      'timeSeconds': result.seconds,
      'progress': p,
      'graphicId': graphic,
    };
    return pngResponse(info, result.frame.png);
  }
}
