import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/automation/domain/editor_grant.dart';

import '../../../tool/mcp/catalog.dart';
import 'desktop_session.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final catalog = File('tool/mcp/tools.json');

  test('desktop catalog matches the in-memory Dart registry', () async {
    expect(
      await catalog.readAsString(),
      await generateCatalog(),
      reason: 'Regenerate with flutter test tool/mcp/export_catalog.dart',
    );
  });

  for (final client in DesktopClient.values) {
    test(
      '${client.name} updated adapter lists offline, reads live and stops on revoke',
      () async {
        final home = await Directory('/tmp').createTemp('mb6');
        addTearDown(() => home.delete(recursive: true));
        final env = {'HOME': home.path, 'CODEX_HOME': '${home.path}/.codex'};
        Future<void> install(String argument, String expected) async {
          final setup = await Process.run('/usr/bin/python3', [
            '-I',
            'tool/mcp/setup.py',
            argument,
          ], environment: env);
          expect(setup.exitCode, 0, reason: setup.stderr as String);
          expect((setup.stdout as String).trim(), expected);
        }

        await install(client.name, 'installed');
        final codex = client == DesktopClient.codex;
        final directory = codex
            ? '.codex/mbsketch'
            : 'Library/Application Support/MBSketch MCP/${client.name}';
        final adapter = '${home.path}/$directory/mbsketch.py';
        await File(adapter).writeAsString('# previous test version');
        await install('--update-${client.name}', 'updated');

        Future<Map> request(String method, [Map? params]) async {
          final process = await Process.start(
            '/usr/bin/python3',
            ['-I', adapter, if (!codex) client.name],
            workingDirectory: home.path,
            environment: env,
          );
          final output = utf8.decoder.bind(process.stdout).join();
          final errors = utf8.decoder.bind(process.stderr).join();
          process.stdin.writeln(
            jsonEncode({
              'jsonrpc': '2.0',
              'id': 1,
              'method': method,
              'params': ?params,
            }),
          );
          await process.stdin.close();
          expect(await process.exitCode, 0, reason: await errors);
          return jsonDecode(await output)['result'] as Map;
        }

        final entries = jsonDecode(await catalog.readAsString()) as List;
        expect(
          (await request('tools/list'))['tools'],
          entries.map((entry) => entry['tool']).toList(),
        );
        final folder = Directory(
          '${home.path}/Library/Containers/com.mbsketch.app/Data/tmp',
        );
        await folder.create(recursive: true);
        expect(
          (await Process.run('/bin/chmod', ['700', folder.path])).exitCode,
          0,
        );
        final session = await DesktopSession.open(
          client: client,
          socketDirectory: folder,
        );
        Future<Map> read() =>
            request('tools/call', {'name': 'get_editor_context'});
        final context = (await read())['structuredContent'];
        expect(context['activeSceneId'], session.editor.state.scene.id);
        if (codex && const bool.fromEnvironment('DESKTOP_MCP_TEST')) {
          final probe = await Process.run('/usr/bin/python3', [
            'tool/qa/codex_mcp_probe.py',
            '--desktop',
            '--registered',
          ], environment: env);
          expect(probe.exitCode, 0, reason: probe.stderr as String);
          final summary = jsonDecode(
            (probe.stdout as String).trim().split('\n').last,
          );
          expect(summary['sceneCount'], context['sceneCount']);
        }
        await session.endpoint.close();
        expect((await read())['isError'], true);
        expect(session.editor.canUndo, false);
      },
      skip:
          !Platform.isMacOS ||
          (client == DesktopClient.codex &&
              !File(
                '/Applications/ChatGPT.app/Contents/Resources/codex-cli/CodexCLI.app/Contents/MacOS/codex',
              ).existsSync() &&
              !File('/Applications/Codex.app/Contents/Resources/codex')
                  .existsSync()),
    );
  }
}
