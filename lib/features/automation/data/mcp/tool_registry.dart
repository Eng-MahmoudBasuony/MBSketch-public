import 'package:mcp_dart/mcp_dart.dart';

import '../../domain/editor_grant.dart';
import 'tools/context_tool.dart';
import 'tools/drawing_tool_registrar.dart';
import 'tools/drawing_tools.dart';
import 'tools/edit_tools.dart';
import 'tools/visual_tools.dart';

/// Discovery follows this grant. The editor rechecks access on each call.
McpServer createEditorServer(EditorGrant grant, {void Function()? onRead}) {
  final server = McpServer(
    const Implementation(name: 'MBSketch', version: '1.0.0'),
    options: const McpServerOptions(protocol: McpProtocol.stable),
  );
  registerContextTool(server, grant, onRead: onRead);
  if (!grant.visual) return server;

  registerVisualTools(server, grant);
  final drawing = DrawingToolRegistrar(server, grant);
  registerDrawingReads(drawing);
  if (grant.canEdit) {
    registerDrawingEdits(drawing);
    registerEditTools(server, grant);
  }
  return server;
}
