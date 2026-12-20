import 'package:flutter/services.dart' show rootBundle;
import 'package:mcp_dart/mcp_dart.dart';

import '../../../domain/editor_grant.dart';
import '../../../domain/video_style.dart';
import 'tool_response.dart';
import 'tool_schema.dart';

JsonSchema styleIdSchema() => JsonSchema.string(
  enumValues: VideoStyle.values.map((style) => style.name).toList(),
);

/// Static choices are safe to show before connecting a document.
Map<String, dynamic> publicStyleGallery() => {
  'styles': [for (final item in VideoStyle.values) item.describe()],
  'selection':
      'Use the interactive gallery when available. Otherwise show the image and ask for a number or custom reference. '
      'Wait for confirmation. Carry the chosen styleId into create_video. Cards 7–9 are reference images. '
      'For a custom reference use its staged imageId in brand.references. Never apply a style to the current project from this selection.',
};

/// These are public bundled references, independent of project frame access.
void registerStyleGallery(McpServer server, EditorGrant grant) {
  Future<CallToolResult> load(
    VideoStyle? style,
    bool Function() cancelled,
  ) async {
    if (!grant.active) return readError(ReadFailure.revoked);
    try {
      final bytes = await rootBundle.load(
        style?.asset ?? VideoStyle.galleryAsset,
      );
      if (!grant.active) return readError(ReadFailure.revoked);
      if (cancelled()) return readError(ReadFailure.cancelled);
      final info = style?.describe() ?? publicStyleGallery();
      return pngResponse(
        info,
        bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
      );
    } on Exception {
      return toolError('STYLE_PREVIEW_UNAVAILABLE');
    }
  }

  server.registerTool(
    'list_drawing_styles',
    description: 'Show the numbered style gallery when planning a new video. The same FTP upload diagram illustrates each style. No project content is read.',
    inputSchema: closedSchema({}),
    annotations: readHints,
    callback: (args, extra) async {
      if (args.isNotEmpty) return invalidArguments();
      return load(null, () => extra.signal.aborted);
    },
  );
  server.registerTool(
    'preview_drawing_style',
    description: 'Show one bundled PNG by styleId. Preview does not apply a change. Pass the chosen styleId to create_video.',
    inputSchema: closedSchema({'styleId': styleIdSchema()}),
    annotations: readHints,
    callback: (args, extra) async {
      final style = VideoStyle.values
          .where((s) => s.name == args['styleId'])
          .firstOrNull;
      if (args.length != 1 || style == null) return invalidArguments();
      return load(style, () => extra.signal.aborted);
    },
  );
}
