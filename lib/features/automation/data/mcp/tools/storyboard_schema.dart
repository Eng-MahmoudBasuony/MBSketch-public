import 'package:mcp_dart/mcp_dart.dart';

import '../../../domain/tracing/storyboard_sketch.dart';
import '../../../domain/video_storyboard.dart';
import 'tool_schema.dart';

JsonObject storyboardLayerSchema() {
  final path = JsonSchema.string(maxLength: StoryboardSketch.maxPath);
  final color = JsonSchema.string(pattern: r'^#[0-9a-fA-F]{6}$');
  return JsonSchema.object(
    additionalProperties: false,
    required: [
      'kind',
      'value',
      'color',
      'x',
      'y',
      'width',
      'height',
      'seconds',
    ],
    properties: {
      'kind': JsonSchema.string(
        enumValues: [
          'text',
          'path',
          'reference',
          'illustration',
          StoryboardSketch.kind,
        ],
      ),
      'value': JsonSchema.string(maxLength: VideoStoryboard.maxPath),
      'color': color,
      for (final field in ['x', 'y', 'width', 'height'])
        field: JsonSchema.number(minimum: 0),
      'seconds': JsonSchema.number(minimum: .1, maximum: 15),
      'strokes': JsonSchema.array(
        items: path,
        minItems: 1,
        maxItems: StoryboardSketch.maxStrokes,
      ),
      'fills': JsonSchema.array(
        items: closedSchema({'path': path, 'color': color}),
        minItems: 1,
        maxItems: StoryboardSketch.maxFills,
      ),
    },
  );
}
