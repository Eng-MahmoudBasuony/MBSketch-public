import 'package:mcp_dart/mcp_dart.dart';

import '../../../domain/drawing_style.dart' show drawingPresets;
import 'drawing_tool_registrar.dart';

void registerDrawingReads(DrawingToolRegistrar registrar) {
  final id = JsonSchema.string();

  registrar.register(
    'get_drawing_style',
    'Inspect layer ink, project settings, available hand IDs and style presets.',
  );
  registrar.register(
    'get_strokes',
    'List strokes in reveal order with endpoints, length and one-based IDs. Negative IDs indicate reversal.',
  );
  registrar.register(
    'validate_drawing',
    'Check route support and compare pen travel.',
  );
  registrar.register(
    'preview_drawing',
    'Render the active scene at layer progress 0–1, optionally for a pending edit.',
    fields: {
      'progress': JsonSchema.number(minimum: 0, maximum: 1),
      'proposalId': id,
    },
    optional: ['proposalId'],
  );
}

void registerDrawingEdits(DrawingToolRegistrar registrar) {
  final id = JsonSchema.string();
  registrar.register(
    'set_drawing_style',
    'Apply a solid outline preset to one layer, preserving fills. Optionally optimize travel.',
    write: true,
    fields: {
      'style': JsonSchema.string(enumValues: drawingPresets.keys.toList()),
      'optimize': JsonSchema.boolean(),
    },
    optional: ['optimize'],
  );
  registrar.register(
    'set_pen_style',
    'Set solid outlines on one graphic to #RRGGBB and width 1–12.',
    write: true,
    fields: {'color': id, 'width': JsonSchema.number(minimum: 1, maximum: 12)},
  );
  registrar.register(
    'set_hand_style',
    'Choose a project-wide hand ID from get_drawing_style. Use graphicId for preview timing.',
    write: true,
    fields: {'hand': JsonSchema.integer(minimum: 0)},
  );
  registrar.register(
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
  registrar.register(
    'reverse_stroke',
    'Reverse the contour identified by its positive source ID.',
    write: true,
    fields: {'strokeId': JsonSchema.integer(minimum: 1, maximum: 256)},
  );
  registrar.register(
    'optimize_strokes',
    'Reduce pen-up travel without changing the settled artwork.',
    write: true,
  );
}
