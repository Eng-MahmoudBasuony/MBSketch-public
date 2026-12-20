import 'package:mcp_dart/mcp_dart.dart';

import '../../domain/editor_grant.dart';
import 'tools/brand_tools.dart';
import 'tools/context_tool.dart';
import 'tools/create_video_tool.dart';
import 'tools/creation_workflow_tool.dart';
import 'tools/drawing_tool_registrar.dart';
import 'tools/drawing_tools.dart';
import 'tools/edit_tools.dart';
import 'tools/export_video_tool.dart';
import 'tools/narration_tool.dart';
import 'tools/visual_tools.dart';
import 'tools/style_gallery.dart';
import 'tools/review_tools.dart';

/// Discovery follows this grant. The editor rechecks access on each call.
McpServer createEditorServer(EditorGrant grant, {void Function()? onRead}) {
  final server = McpServer(
    const Implementation(name: 'MBSketch', version: '1.0.0'),
    options: const McpServerOptions(
      instructions: creationInstructions,
      protocol: McpProtocol.stable,
    ),
  );
  registerStyleGallery(server, grant);
  registerCreationWorkflow(server, grant);
  registerContextTool(server, grant, onRead: onRead);
  if (!grant.visual) return server;

  registerBrandTools(server, grant);
  registerVisualTools(server, grant);
  final drawing = DrawingToolRegistrar(server, grant);
  registerDrawingReads(drawing);
  if (grant.canEdit) {
    registerDrawingEdits(drawing);
    registerEditTools(server, grant);
    registerNarrationSync(server, grant);
    registerVideoCreation(server, grant);
    registerVideoExport(server, grant);
    registerReviewTools(server, grant);
  }
  return server;
}
