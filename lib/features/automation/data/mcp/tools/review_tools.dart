import 'dart:convert';

import 'package:mcp_dart/mcp_dart.dart';

import '../../../domain/editor_edits.dart';
import '../../../domain/editor_grant.dart';
import '../../../domain/visual_review/review_session.dart';
import '../../production/video_export_job.dart';
import '../../production/verification/export_verification.dart';
import 'review_schema.dart';
import 'tool_response.dart';
import 'tool_schema.dart';

void registerReviewTools(McpServer server, EditorGrant grant) {
  for (final entry in reviewInputs.entries) {
    final name = entry.key;
    final fields = {
      'proposalId': JsonSchema.string(minLength: 1),
      ...entry.value,
    };
    final required = fields.keys
        .where((k) => !{'mode', 'cursor', 'index'}.contains(k))
        .toList();
    final write = {
      'submit_visual_review',
      'prepare_video_fixes',
      'apply_video_fixes',
    }.contains(name);
    server.registerTool(
      name,
      description: 'Full access only. ${reviewHelp[name]}',
      annotations: write ? writeHints : readHints,
      inputSchema: JsonSchema.object(
        properties: fields,
        required: required,
        additionalProperties: false,
      ),
      callback: (args, extra) async {
        if (!required.every(args.containsKey) ||
            !args.keys.every(fields.containsKey) ||
            args.values.contains(null) ||
            extra.signal.aborted) {
          return invalidArguments();
        }
        try {
          final session = ReviewSession.open(
            grant,
            args['proposalId'] as String,
          );
          bool valid() => !extra.signal.aborted && session.current;
          return await session.run(() => _dispatch(name, session, args, valid));
        } on EditFailure catch (e) {
          return toolError(e.code);
        } on ReadFailure catch (e) {
          return readError(e);
        } on TypeError {
          return invalidArguments();
        } catch (_) {
          return toolError('REVIEW_FAILED');
        }
      },
    );
  }
}

Future<CallToolResult> _dispatch(
  String name,
  ReviewSession session,
  Map<String, dynamic> args,
  bool Function() valid,
) async {
  final grant = session.grant;
  switch (name) {
    case 'get_review_frames':
      final mode = args['mode'] ?? 'overview';
      if (!{'overview', 'events'}.contains(mode)) return invalidArguments();
      final page = await session.page(
        mode == 'events',
        args['cursor'] ?? 0,
        valid,
      );
      return _reply(page.info, page.png);
    case 'submit_visual_review':
      session.submit(args['frames'], args['issues']);
    case 'prepare_video_fixes':
      await session.prepare(valid);
    case 'compare_video_fixes':
      final index = args['index'] ?? 0;
      final pair = session.compare(args['fixId'], index);
      return _reply({
        'index': index,
        'proposalId': session.id,
        'fixId': args['fixId'],
      }, pair);
    case 'apply_video_fixes':
      if (args['accept'] == true && VideoExportJob.running(grant)) {
        throw const EditFailure('EXPORT_BUSY');
      }
      return _reply(session.decide(args['fixId'], args['accept']));
    case 'verify_video_export':
      final job = VideoExportJob.request(
        grant,
        session.id,
        ExportAction.result,
      );
      final result = await verifyExport(
        session.plan,
        job['video'] as String,
        session.renderer,
        valid,
      );
      if (!valid()) throw const EditFailure('STALE_CONTEXT');
      session.verification = result;
      return _reply(result);
  }
  final report = session.report(showPair: name == 'get_quality_report');
  if (name != 'get_quality_report') {
    report.removeWhere((k, v) => k == 'before' || k == 'after');
  }
  return _reply(report);
}

CallToolResult _reply(
  Map<String, dynamic> info, [
  List<String> images = const [],
]) {
  final summary = Map.of(info)
    ..remove('before')
    ..remove('after');
  return CallToolResult(
    structuredContent: info,
    content: [
      TextContent(text: jsonEncode(summary)),
      for (final png in images) ImageContent(data: png, mimeType: 'image/png'),
    ],
  );
}
