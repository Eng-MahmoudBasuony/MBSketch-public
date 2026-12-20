import 'dart:async';
import 'dart:convert';

import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/automation/data/mcp/tool_registry.dart';
import 'package:mbsketch/features/automation/data/mcp/tools/style_gallery.dart';
import 'package:mbsketch/features/automation/domain/editor_edits.dart';
import 'package:mbsketch/features/automation/domain/editor_grant.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mcp_dart/mcp_dart.dart';

const _views = {
  'export_video': 'export-dashboard',
  'get_quality_report': 'quality-review',
  'list_drawing_styles': 'style-gallery',
};

/// Discover the public wire contract without opening a port or reading a project.
Future<List<Tool>> _discover(
  EditorCubit editor, {
  required bool visual,
  EditAccess access = EditAccess.readOnly,
}) async {
  final grant = EditorGrant(editor, visual: visual, access: access);
  final server = createEditorServer(grant);
  final client = McpClient(
    const Implementation(name: 'catalog', version: '1'),
    options: const McpClientOptions(
      protocol: McpProtocol.legacy,
      capabilities: ClientCapabilities(),
    ),
  );
  final requests = StreamController<List<int>>();
  final replies = StreamController<List<int>>();
  try {
    await server.connect(
      IOStreamTransport(stream: requests.stream, sink: replies.sink),
    );
    await client.connect(
      IOStreamTransport(stream: replies.stream, sink: requests.sink),
    );
    final result = await client.listTools();
    if (result.nextCursor != null) throw StateError('Incomplete MCP tool list');
    return result.tools;
  } finally {
    grant.revoke();
    await Future.wait([client.close(), server.close()]);
  }
}

Future<String> generateCatalog() async {
  final store = ArtworkStore();
  final editor = EditorCubit(store);
  try {
    final metadata = await _discover(editor, visual: false);
    final visual = await _discover(editor, visual: true);
    final all = await _discover(editor, visual: true, access: EditAccess.full);
    final levels = {
      for (final tool in all) tool.name: 'edit',
      for (final tool in visual) tool.name: 'visual',
      for (final tool in metadata) tool.name: 'metadata',
    };
    if (levels.length != all.length || all.isEmpty) {
      throw StateError('Inconsistent MCP tool lists');
    }
    final lines = [
      for (final tool in all)
        jsonEncode({
          'access': levels[tool.name],
          'tool': tool.toJson(),
          if (tool.name == 'list_drawing_styles')
            'publicGallery': publicStyleGallery(),
          if (_views[tool.name] case final view?)
            'ui': {'resourceUri': 'ui://mbsketch/$view.html'},
        }),
    ];
    return '[\n  ${lines.join(',\n  ')}\n]\n';
  } finally {
    await editor.close();
    store.dispose();
  }
}
