import 'package:mcp_dart/mcp_dart.dart';

import '../../../domain/narration/video_script.dart';
import '../../../domain/video_storyboard.dart';
import 'tool_schema.dart';

JsonObject scriptSchema() => closedSchema({
  'title': JsonSchema.string(maxLength: 80),
  'voice': JsonSchema.string(enumValues: VideoScript.voices),
  'scenes': JsonSchema.array(
    minItems: 1,
    maxItems: VideoStoryboard.maxScenes,
    items: JsonSchema.array(
      minItems: 1,
      maxItems: VideoScript.maxLines,
      items: closedSchema({
        'text': JsonSchema.string(maxLength: 280),
        'layers': JsonSchema.integer(
          minimum: 1,
          maximum: VideoStoryboard.maxLayers,
        ),
      }),
    ),
  ),
});
