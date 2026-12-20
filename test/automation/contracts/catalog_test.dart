import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/automation/domain/editor_edits.dart';

import 'desktop_session.dart';

const metadata = {
  'get_creation_workflow',
  'get_editor_context',
  'list_drawing_styles',
  'preview_drawing_style',
};
const reads = {
  ...metadata,
  'get_brand_style',
  'get_scene',
  'render_frame',
  'get_drawing_style',
  'get_strokes',
  'validate_drawing',
  'preview_drawing',
};
const writes = {
  'submit_visual_review',
  'prepare_video_fixes',
  'apply_video_fixes',
  'sync_scene_narration',
  'auto_time_drawing',
  'trace_image',
  'stage_style_image',
  'create_video',
  'export_video',
  'cancel_export',
  'set_graphic_duration',
  'set_drawing_style',
  'set_pen_style',
  'set_hand_style',
  'reorder_strokes',
  'reverse_stroke',
  'optimize_strokes',
};
const allTools = {
  'get_review_frames',
  'get_quality_report',
  'compare_video_fixes',
  'verify_video_export',
  ...reads,
  ...writes,
  'get_edit_status',
  'get_export_status',
  'get_export_result',
};

Map<String, Map> indexTools(List tools, Set<String> expected) {
  expect(tools.map((t) => t['name']), unorderedEquals(expected));
  return {for (final tool in tools) tool['name'] as String: tool as Map};
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final mode in [
    (EditAccess.readOnly, false, metadata),
    (EditAccess.readOnly, true, reads),
    (EditAccess.ask, true, allTools),
    (EditAccess.full, true, allTools),
  ]) {
    final (access, visual, allowed) = mode;
    test('catalog for ${access.name}, visual=$visual', () async {
      final session = await DesktopSession.open(access: access, visual: visual);
      final adapter = indexTools(
        await session.catalog(fromEditor: false),
        allTools,
      );
      final server = indexTools(
        await session.catalog(fromEditor: true),
        allowed,
      );
      for (final name in allTools) {
        final hints = {
          'readOnlyHint': !writes.contains(name),
          'destructiveHint': writes.contains(name),
          'openWorldHint': false,
          'idempotentHint': false,
        };
        expect(adapter[name]!['annotations'], hints, reason: name);
        if (!allowed.contains(name)) {
          final denied = await session.call(name);
          expect(denied['isError'], true, reason: name);
          expect(
            denied['content'].single['text'],
            startsWith(reads.contains(name) ? 'Reconnect' : 'READ_ONLY'),
            reason: name,
          );
          continue;
        }
        expect(adapter[name], server[name], reason: name);
      }
      expect(session.editor.canUndo, false);
    }, skip: !Platform.isMacOS);
  }
}
