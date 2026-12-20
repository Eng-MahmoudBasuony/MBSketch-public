import 'package:mcp_dart/mcp_dart.dart';

import '../../../domain/creation_workflow.dart';
import '../../../domain/editor_grant.dart';
import 'tool_response.dart';
import 'tool_schema.dart';

const creationInstructions =
    'For a new MBSketch video brief, call get_creation_workflow first. '
    'Greet once in the user’s language and ask one missing question at a time. '
    'Use existing answers. If no editor is connected, start with the materials the user has, '
    'including an idea, script, recording, video or assets. Skip intake for ordinary edits. '
    'Pass only categories, never script text, files or paths. On follow-ups set returning=true '
    'and resend all materials and known field names, including choices left to you. '
    'An idea with a stated topic means materials=[idea] and known=[topic]. '
    'Mark script known if the user has no script or requests writing. Use locale=ar for Arabic. '
    'When style is missing show list_drawing_styles and offer a custom image. Keep the chosen styleId for create_video. '
    'For custom artwork agree on palette, line weight and visual direction. Use authorized references with an available image generator. '
    'Stage references and new artwork separately via stage_style_image. Put only the reference IDs in brand.references and artwork IDs in scene layers. '
    'For diagrams and explainer cartoons plan the drawing order. Prefer one sketch per subject, about three major strokes then color, followed by connectors after both endpoints exist. Count each sketch once for narration. '
    'In create_video use kind illustration with penInk for generated artwork. Count it as one input layer per script line. Reserve reference for intentionally static images. '
    'For editable parts of flat images or complex SVG, call trace_image with separate=local for geometry or separate=visual for object recognition with Script Studio permission. Inspect partIds, then refresh the snapshot before sync. '
    'For a delegated complete video, write the narration lines in create_video, mapping each to its consecutive layer count. Once applied, inspect get_review_frames overview pages with vision and events around problems. Submit only inspected frames via submit_visual_review. '
    'Use prepare_video_fixes and compare_video_fixes for each change. With authorization apply_video_fixes only for improvements, then repeat review on the new proposalId (maximum two repairs). Show get_quality_report. If vision unavailable disclose skipped review. '
    'Call export_video once with the current proposalId. Poll get_export_status until completed, failed or cancelled. On completion call get_export_result and verify_video_export, then refresh get_quality_report. Disclose partial checks or warnings. '
    'For narration sync, use sync_scene_narration on a scene with existing voice clips. Use layerCounts only when clip boundaries are known. '
    'For independent visual sync use semantic.visual=true without targets. For speech order and separation also set semantic.reorder=true and omit layerCounts. For manual aliases inspect get_scene and get_strokes, infer semantic.targets from the script and artwork, and let the local model time them. '
    'Check matches and unmatchedCount before claiming alignment. '
    'Use guided by default, auto for delegated choices, professional for a detailed brief.';

void registerCreationWorkflow(McpServer server, EditorGrant grant) {
  JsonSchema choices(List<Enum> values) =>
      JsonSchema.string(enumValues: values.map((v) => v.name).toList());
  JsonSchema multiple(List<Enum> values) =>
      JsonSchema.array(items: choices(values), maxItems: values.length);
  final fields = {
    'locale': JsonSchema.string(enumValues: ['ar', 'en']),
    'mode': choices(CreationMode.values),
    'materials': multiple(StartingMaterial.values),
    'known': multiple(BriefField.values),
    'returning': JsonSchema.boolean(),
  };
  server.registerTool(
    'get_creation_workflow',
    description: creationInstructions,
    annotations: readHints,
    inputSchema: JsonSchema.object(
      properties: fields,
      additionalProperties: false,
    ),
    callback: (args, extra) async {
      if (!grant.active) return readError(ReadFailure.revoked);
      if (extra.signal.aborted) return readError(ReadFailure.cancelled);
      final locale = args['locale'] ?? 'en';
      final returning = args['returning'] ?? false;
      if (args.keys.any((key) => !fields.containsKey(key)) ||
          args.values.contains(null) ||
          returning is! bool ||
          !const ['ar', 'en'].contains(locale)) {
        return invalidArguments();
      }
      try {
        final mode = args['mode'] ?? 'guided';
        if (mode is! String) return invalidArguments();
        final flow = CreationWorkflow(
          mode: CreationMode.values.byName(mode),
          materials: _parse(args['materials'], StartingMaterial.values),
          known: _parse(args['known'], BriefField.values),
          returning: returning,
        );
        return CallToolResult.fromStructuredContent(
          flow.next(arabic: locale == 'ar'),
        );
      } on ArgumentError {
        return invalidArguments();
      }
    },
  );
}

Set<T> _parse<T extends Enum>(Object? raw, List<T> choices) {
  if (raw == null) return {};
  if (raw is! List || raw.length > choices.length) throw ArgumentError();
  final result = <T>{};
  for (final entry in raw) {
    if (entry is! String || !result.add(choices.byName(entry))) {
      throw ArgumentError();
    }
  }
  return result;
}
