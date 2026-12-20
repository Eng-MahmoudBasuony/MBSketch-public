import 'package:mcp_dart/mcp_dart.dart';

import '../../../domain/editor_edits.dart';
import '../../../domain/editor_grant.dart';
import 'tool_response.dart';
import 'tool_schema.dart';

void registerNarrationSync(McpServer server, EditorGrant grant) {
  server.registerTool(
    'sync_scene_narration',
    description: 'Fit all visible layers in the active scene to its existing voiceover. Clear selection first. Detect speech energy and pauses locally, without transcription by default. To align words, use semantic with the installed offline speech model. For automatic visual sync set semantic.visual=true without targets. Requires Advanced permission to share layer images and transcript with Script Studio. Otherwise inspect the scene and infer short spoken synonyms or phrases for each graphicId from its visual meaning and script. Omit targets to match text and names directly. Optional stroke is 1-based in pen playback order for paced paths. No timestamps needed. To separate simple source-viewport pen paths into editable layers and reorder by speech, set semantic.visual and semantic.reorder true and omit layerCounts. Otherwise preserve order. Unmatched layers share remaining time. Returns timing matches, no transcript. Optional layerCounts maps consecutive visible layers to each chronological audio clip, e.g. [1,3]. By default distribute across all speech. Changes delays, durations and possibly hold. Keeps audio and camera cues. One Undo.',
    annotations: writeHints,
    inputSchema: JsonSchema.object(
      properties: {
        'snapshotId': JsonSchema.string(),
        'semantic': JsonSchema.object(
          properties: {
            'reorder': JsonSchema.boolean(),
            'visual': JsonSchema.boolean(),
            'language': JsonSchema.string(enumValues: ['auto', 'ar', 'en']),
            'vocabulary': JsonSchema.string(maxLength: 500),
            'targets': JsonSchema.array(
              maxItems: 128,
              items: JsonSchema.object(
                properties: {
                  'graphicId': JsonSchema.string(),
                  'terms': JsonSchema.array(
                    minItems: 1,
                    maxItems: 8,
                    items: JsonSchema.string(maxLength: 80),
                  ),
                  'stroke': JsonSchema.integer(minimum: 1, maximum: 10000),
                },
                required: ['graphicId', 'terms'],
                additionalProperties: false,
              ),
            ),
          },
          additionalProperties: false,
        ),
        'layerCounts': JsonSchema.array(
          items: JsonSchema.integer(minimum: 1, maximum: 256),
          minItems: 1,
          maxItems: 32,
        ),
      },
      required: ['snapshotId'],
      additionalProperties: false,
    ),
    callback: (args, extra) async {
      final id = args['snapshotId'];
      if (id is! String ||
          args.keys.any(
            (k) => k != 'snapshotId' && k != 'layerCounts' && k != 'semantic',
          ) ||
          (args.containsKey('semantic') && args['semantic'] is! Map) ||
          (args.containsKey('layerCounts') && args['layerCounts'] is! List)) {
        return invalidArguments();
      }
      try {
        final result = await grant.changeDrawing(
          id,
          '',
          'sync_scene_narration',
          args,
          cancelled: () => extra.signal.aborted,
        );
        return CallToolResult.fromStructuredContent(result);
      } on ReadFailure catch (e) {
        return readError(e);
      } on EditFailure catch (e) {
        return toolError(e.code);
      } catch (_) {
        return toolError('SYNC_FAILED');
      }
    },
  );
}
