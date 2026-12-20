import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/automation/domain/editor_edits.dart';

import 'desktop_session.dart';

Graphic line() => Graphic(text: 'FTP', duration: 1);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('desktop refuses to edit a scene without narration', () async {
    final project = DoodleProject(
      scenes: [
        Scene(graphics: [line()]),
      ],
    );
    final session = await DesktopSession.open(
      access: EditAccess.full,
      project: project,
    );
    final context = (await session.call(
      'get_editor_context',
    ))['structuredContent'];
    final result = await session.call(
      'sync_scene_narration',
      args: {'snapshotId': context['snapshotId']},
    );
    expect(result['isError'], true);
    expect(result['content'].single['text'], 'NO_NARRATION');
    expect(session.editor.canUndo, false);
  }, skip: !Platform.isMacOS);

  test(
    'real voice decoding requires approval and undoes the whole scene',
    () async {
      final audio = await Process.run('ffmpeg', [
        '-loglevel',
        'error',
        '-f',
        'lavfi',
        '-i',
        'sine=frequency=440:duration=2',
        '-af',
        "volume=enable='between(t,0.6,1.1)':volume=0",
        '-f',
        'wav',
        '-',
      ], stdoutEncoding: null);
      expect(audio.exitCode, 0);
      final clip = AudioClip(
        name: 'voice.wav',
        data: base64Encode(audio.stdout as List<int>),
      );
      final project = DoodleProject(
        scenes: [
          Scene(graphics: [line()], voiceover: clip),
        ],
      );
      final session = await DesktopSession.open(
        access: EditAccess.ask,
        project: project,
      );
      final context = (await session.call(
        'get_editor_context',
      ))['structuredContent'];
      final response = await session.call(
        'sync_scene_narration',
        args: {'snapshotId': context['snapshotId']},
      );
      final info = response['structuredContent'];
      expect(info['status'], 'pending');
      expect(info['pauseCount'], 1);
      expect(session.editor.canUndo, false);
      session.grant.edits.decide(info['proposalId'], true);
      expect(
        session.editor.state.project.scenes.single.voiceover?.data,
        clip.data,
      );
      expect(session.editor.canUndo, true);
      session.editor.undo();
      expect(session.editor.state.project.toJson(), project.toJson());
    },
    skip:
        !Platform.isMacOS || !const bool.fromEnvironment('NATIVE_EXPORT_TEST'),
  );
}
