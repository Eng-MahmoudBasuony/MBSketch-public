import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/automation/data/endpoint_io.dart';
import 'package:mbsketch/features/automation/domain/editor_edits.dart';
import 'package:mbsketch/features/automation/presentation/connection_cubit.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'Codex reads the selected graphic from the flutter pub get example',
    () async {
      final file = File(
        'docs/examples/flutter-pub-get/flutter-pub-get.mbsketch',
      );
      final project = DoodleProject.decode(await file.readAsString());
      final store = ArtworkStore();
      final editor = EditorCubit(store, project: project);
      final connection = ConnectionCubit(editor, LocalEditorEndpoint.bind);
      addTearDown(() async {
        await connection.close();
        await editor.close();
        store.dispose();
      });
      await editor.rebuild();
      expect(editor.state.error, isNull);
      final graphic = editor.state.scene.graphics.firstWhere((g) => !g.locked);
      editor.select(graphic.id);
      await connection.start(visual: true);
      final server = connection.endpoint!;
      final outputDir = await Directory.systemTemp.createTemp('visual-probe');
      addTearDown(() => outputDir.delete(recursive: true));
      final probe = await Process.start('python3', [
        'tool/qa/codex_mcp_probe.py',
        server.url.port.toString(),
        '--frames',
        '0',
        '2.4',
        '9.9',
        '--output',
        outputDir.path,
        if (const bool.fromEnvironment('DESKTOP_MCP_TEST')) '--desktop',
      ]);
      final output = utf8.decoder.bind(probe.stdout).join();
      final errors = utf8.decoder.bind(probe.stderr).join();
      probe.stdin.writeln(server.token);
      await probe.stdin.close();
      expect(await probe.exitCode, 0, reason: await errors);
      final result = (await output).trim();
      // Only the public example is printed. Never print credentials.
      // ignore: avoid_print
      print(result);
      final summary = jsonDecode(result.split('\n').last);
      expect(summary['sceneCount'], project.scenes.length);
      expect(summary['selectedGraphicIds'], [graphic.id]);
      expect(summary['durationSeconds'], editor.state.plan!.duration);
      expect(summary['graphicCount'], editor.state.scene.graphics.length);
      expect(summary['frames'], hasLength(3));
      final scene = jsonDecode(
        await File("${summary['directory']}/scene.json").readAsString(),
      );
      expect(scene['graphics'], hasLength(15));
      expect(editor.canUndo, false);
      // Exercise an actual write only on this in-memory fixture.
      await connection.stop();
      await connection.start(access: EditAccess.full);
      final writeServer = connection.endpoint!;
      final edit = await Process.start('python3', [
        'tool/qa/codex_mcp_probe.py',
        writeServer.url.port.toString(),
        '--edit',
        graphic.id,
        (graphic.duration * 2).toString(),
        if (const bool.fromEnvironment('DESKTOP_MCP_TEST')) '--desktop',
      ]);
      final edited = utf8.decoder.bind(edit.stdout).join();
      final failed = utf8.decoder.bind(edit.stderr).join();
      edit.stdin.writeln(writeServer.token);
      await edit.stdin.close();
      expect(await edit.exitCode, 0, reason: await failed);
      expect(
        jsonDecode((await edited).trim().split('\n').last)['edit']['status'],
        'applied',
      );
      expect(
        editor.state.scene.graphics
            .firstWhere((g) => g.id == graphic.id)
            .duration,
        graphic.duration * 2,
      );
      editor.undo();
      expect(editor.state.project.toJson(), project.toJson());
      await editor.rebuild();
      final illustration = editor.state.scene.graphics.firstWhere(
        (g) => g.name == 'Manifest illustration',
      );
      editor.select(illustration.id);
      final styling = await Process.start('python3', [
        'tool/qa/codex_mcp_probe.py',
        writeServer.url.port.toString(),
        '--drawing',
        'set_drawing_style',
        illustration.id,
        '{"style":"petrol","optimize":true}',
        if (const bool.fromEnvironment('DESKTOP_MCP_TEST')) '--desktop',
      ]);
      final styled = utf8.decoder.bind(styling.stdout).join();
      final styleErrors = utf8.decoder.bind(styling.stderr).join();
      styling.stdin.writeln(writeServer.token);
      await styling.stdin.close();
      expect(await styling.exitCode, 0, reason: await styleErrors);
      final drawing = jsonDecode(
        (await styled).trim().split('\n').last,
      )['drawing'];
      expect(drawing['status'], 'applied');
      expect(drawing['afterTravel'], lessThan(drawing['beforeTravel']));
      editor.undo();
      expect(editor.state.project.toJson(), project.toJson());
      expect(editor.canUndo, false);
    },
    skip: !Platform.isMacOS || !const bool.fromEnvironment('CODEX_MCP_TEST'),
    timeout: const Timeout(Duration(minutes: 1)),
  );
}
