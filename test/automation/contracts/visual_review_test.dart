import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/automation/domain/editor_edits.dart';

import 'desktop_session.dart';
import 'video_creation_test.dart' show scene, text;

Map info(Map reply) {
  expect(reply['isError'], isNot(true), reason: reply['content'].toString());
  return reply['structuredContent'] as Map;
}

Iterable images(Map reply) =>
    (reply['content'] as List).where((item) => item['type'] == 'image');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('visual review needs full permission', () async {
    for (final access in [EditAccess.readOnly, EditAccess.ask]) {
      final session = await DesktopSession.open(access: access);
      final result = await session.call(
        'get_review_frames',
        args: {'proposalId': 'unavailable'},
      );
      expect(result['isError'], true);
      expect(session.editor.canUndo, false);
    }
  }, skip: !Platform.isMacOS);

  for (final accept in [false, true]) {
    test(
      'reviews sampled images and stages one reversible fix ($accept)',
      () async {
        final session = await DesktopSession.open(
          access: EditAccess.full,
          project: DoodleProject(),
        );
        final editor = session.editor;
        final ctx = info(await session.call('get_editor_context'));
        final created = info(
          await session.call(
            'create_video',
            args: {
              'snapshotId': ctx['snapshotId'],
              'scenes': [
                {
                  ...scene,
                  'zoom': 1,
                  'layers': [
                    {...text, 'value': 'FTP', 'y': 100},
                    {...text, 'value': 'Server', 'y': 145},
                  ],
                },
              ],
            },
          ),
        );
        final original = editor.state.project;
        final id = created['proposalId'];
        Future<Map> call(String name, [Map extra = const {}]) =>
            session.call(name, args: {'proposalId': id, ...extra});
        expect((await call('prepare_video_fixes'))['isError'], true);
        expect((await call('verify_video_export'))['isError'], true);
        final page = await call('get_review_frames');
        final entries = info(page)['frames'] as List;
        expect(images(page), hasLength(entries.length));
        final last = entries.last;
        expect(last['layers'], hasLength(2));
        final frame = last['frame'];
        final issue = {
          'code': 'spacing',
          'frame': frame,
          'layer': 2,
          'otherLayer': 1,
          'reason': 'The captions are too close together',
        };
        Future<Map> submit(int number, Map finding) =>
            call('submit_visual_review', {
              'frames': [number],
              'issues': [finding],
            });
        expect((await submit(frame + 1, issue))['isError'], true);
        expect((await submit(frame, {...issue, 'layer': 3}))['isError'], true);
        info(await submit(frame, issue));
        final draft = info(await call('prepare_video_fixes'));
        final key = {'fixId': draft['fixId']};
        expect(draft['changes'].single['action'], 'moveLabel');
        final premature = await call('apply_video_fixes', {
          ...key,
          'accept': true,
        });
        expect(premature['isError'], true);
        expect(premature['content'].single['text'], 'COMPARE_ALL_CHANGES');
        expect(
          (await call('compare_video_fixes', {...key, 'index': 1}))['isError'],
          true,
        );
        final pair = await call('compare_video_fixes', key);
        expect(images(pair), hasLength(2));
        expect(images(pair).first['data'], isNot(images(pair).last['data']));
        expect(editor.state.project, same(original));
        final decision = {...key, 'accept': accept};
        final result = info(await call('apply_video_fixes', decision));
        expect((await call('apply_video_fixes', decision))['isError'], true);
        if (!accept) {
          expect(result['status'], 'rejected');
          expect(editor.state.project, same(original));
          expect(info(await call('get_quality_report'))['status'], 'rejected');
          return;
        }
        expect(result['status'], 'applied');
        expect(result['proposalId'], isNot(id));
        expect((await call('get_quality_report'))['isError'], true);
        Future<Map> report() => session.call(
          'get_quality_report',
          args: {'proposalId': result['proposalId']},
        );
        final updated = info(await report());
        expect(updated['round'], 1);
        expect(updated['reviewedFrames'], 0);
        expect(editor.state.project.toJson(), isNot(original.toJson()));
        editor.undo();
        expect(editor.state.project.toJson(), original.toJson());
        expect((await report())['isError'], true);
      },
      skip: !Platform.isMacOS,
    );
  }
}
