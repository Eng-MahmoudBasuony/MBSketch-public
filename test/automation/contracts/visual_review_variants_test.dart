import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/automation/domain/editor_edits.dart';
import 'package:mbsketch/features/automation/domain/video_style.dart';

import 'desktop_session.dart';
import 'video_creation_test.dart' show scene;
import 'visual_review_test.dart' show images, info;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final (aspect, style, width) in [
    (1, VideoStyle.cartoon, 432),
    (2, VideoStyle.neon, 768),
  ]) {
    test(
      'event pages retain ${style.name} style and ${width}x768 canvas',
      () async {
        final source = DoodleProject(
          settings: ProjectSettings(aspect: aspect, hand: 4),
        );
        final session = await DesktopSession.open(
          access: EditAccess.full,
          project: source,
        );
        final ctx = info(await session.call('get_editor_context'));
        final proposal = info(
          await session.call(
            'create_video',
            args: {
              'snapshotId': ctx['snapshotId'],
              'styleId': style.name,
              'scenes': [scene],
            },
          ),
        );
        final project = session.editor.state.project;
        expect(project.settings.boardBackground, style.board);
        expect(project.settings.strokeWidth, style.width);
        final key = {'proposalId': proposal['proposalId']};
        Future<Map> page(int cursor) => session.call(
          'get_review_frames',
          args: {...key, 'mode': 'events', 'cursor': cursor},
        );
        final first = await page(0);
        final next = info(first)['nextCursor'] as int;
        expect(next, 4);
        final total = info(first)['total'] as int;
        final entries = <Map>[];
        for (int cursor = 0; cursor < total; cursor += 4) {
          final reply = cursor == 0 ? first : await page(cursor);
          final frames = info(reply)['frames'] as List;
          entries.addAll(frames.cast<Map>());
          expect(images(reply), hasLength(frames.length));
          for (final image in images(reply)) {
            expect(image['mimeType'], 'image/png');
            final bytes = ByteData.sublistView(base64Decode(image['data']));
            expect(bytes.getUint32(16), width);
            expect(bytes.getUint32(20), 768);
          }
        }
        final numbers = entries.map((e) => e['frame'] as int).toList();
        expect(numbers, numbers.toSet().toList()..sort());
        expect(numbers, hasLength(total));
        expect((await page(numbers.length))['isError'], true);
        info(
          await session.call(
            'submit_visual_review',
            args: {
              ...key,
              'frames': numbers,
              'issues': [
                {
                  'frame': numbers.last,
                  'code': 'style',
                  'layer': 1,
                  'reason': 'Check palette contrast manually',
                },
              ],
            },
          ),
        );
        final draft = info(
          await session.call('prepare_video_fixes', args: key),
        );
        expect(draft['status'], 'unchanged');
        expect(draft['reviewedFrames'], numbers.length);
        expect(draft['overviewRemaining'], 0);
        expect(session.editor.state.project, same(project));
      },
      skip: !Platform.isMacOS,
    );
  }
}
