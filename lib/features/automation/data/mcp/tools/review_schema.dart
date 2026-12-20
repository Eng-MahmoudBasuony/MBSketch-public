import 'package:mcp_dart/mcp_dart.dart';

import '../../../domain/visual_review/visual_findings.dart';

final _index = JsonSchema.integer(minimum: 0);
final _layer = JsonSchema.integer(minimum: 1);
final _id = JsonSchema.string(minLength: 1);
final _issue = JsonSchema.object(
  properties: {
    'frame': _index,
    'layer': _layer,
    'otherLayer': _layer,
    'code': JsonSchema.string(enumValues: findingCodes),
    'reason': JsonSchema.string(minLength: 1, maxLength: 240),
  },
  required: ['frame', 'layer', 'code', 'reason'],
  additionalProperties: false,
);

final reviewInputs = <String, Map<String, JsonSchema>>{
  'get_review_frames': {
    'mode': JsonSchema.string(enumValues: ['overview', 'events']),
    'cursor': _index,
  },
  'submit_visual_review': {
    'frames': JsonSchema.array(items: _index, minItems: 1, maxItems: 128),
    'issues': JsonSchema.array(items: _issue, maxItems: 24),
  },
  'prepare_video_fixes': {},
  'compare_video_fixes': {'fixId': _id, 'index': _index},
  'apply_video_fixes': {'fixId': _id, 'accept': JsonSchema.boolean()},
  'get_quality_report': {},
  'verify_video_export': {},
};

const reviewHelp = {
  'get_review_frames': 'Inspect PNGs in frames order. Follow nextCursor. Overview samples speech, zoom and transfers. Events includes adjacent frames for motion.',
  'submit_visual_review': 'Submit inspected frame numbers and visible defects. Use one-based layer numbers from frames. Include otherLayer for overlaps. Replaces findings for these frames only. Empty issues means no observed defects in the sample.',
  'prepare_video_fixes': 'Prepare reversible fixes for reviewed defects without changing the project. Check every change before deciding.',
  'compare_video_fixes': 'Inspect original then proposed PNG at the same time for a zero-based change index.',
  'apply_video_fixes': 'Reject or accept an inspected draft with authorization. Acceptance adds one Undo step and returns a new proposalId requiring fresh review.',
  'get_quality_report': 'Show technical findings, visual coverage, pending comparison and export checks.',
  'verify_video_export': 'Verify the completed export of this proposal against its timeline and rendered samples. Report partial checks explicitly.',
};
