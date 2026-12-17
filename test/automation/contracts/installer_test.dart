import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory home;
  late File config;
  late File adapter;

  setUp(() async {
    home = await Directory.systemTemp.createTemp('mbs-update-');
    addTearDown(() => home.delete(recursive: true));
    config = File('${home.path}/.cursor/mcp.json');
    adapter = File(
      '${home.path}/Library/Application Support/MBSketch MCP/cursor/mbsketch.py',
    );
  });

  Future<String> setup(String argument, {int exitCode = 0}) async {
    final result = await Process.run(
      '/usr/bin/python3',
      ['-I', 'tool/mcp/setup.py', argument],
      environment: {'HOME': home.path, 'CODEX_HOME': '${home.path}/.codex'},
    );
    expect(result.exitCode, exitCode, reason: result.stderr as String);
    return (result.stdout as String).trim();
  }

  Future<String> status() async =>
      jsonDecode(await setup('--status'))['cursor'];

  group('isolated installer', () {
    test(
      'inspection and update-only mode never register new assistants',
      () async {
        expect(await status(), 'install');
        expect(await setup('--update-cursor', exitCode: 1), 'conflict');
        expect(home.listSync(), isEmpty);
      },
    );

    test('upgrades a registered adapter and skips identical files', () async {
      await config.create(recursive: true);
      await config.writeAsString(
        '{"mcpServers":{"other":{"command":"keep"}},"locale":"ar"}',
      );
      expect(await setup('cursor'), 'installed');
      final installed = await config.readAsString();
      final values = jsonDecode(installed);
      expect(values['mcpServers']['other']['command'], 'keep');
      expect(values['locale'], 'ar');
      final archive = await adapter.readAsBytes();
      await adapter.writeAsString('older version');
      expect(await status(), 'update');
      expect(await adapter.readAsString(), 'older version');
      expect(await setup('--update-cursor'), 'updated');
      expect(await adapter.readAsBytes(), archive);
      expect(await status(), 'ready');
      final date = DateTime.utc(2020);
      await adapter.setLastModified(date);
      expect(await setup('cursor'), 'ready');
      expect((await adapter.lastModified()).toUtc(), date);
      expect(await config.readAsString(), installed);
    });

    test('conflicting and malformed settings are never replaced', () async {
      await config.create(recursive: true);
      for (final invalid in [
        '{"mcpServers":{"mbsketch":{"command":"other"}}}',
        '{broken',
      ]) {
        await config.writeAsString(invalid);
        expect(await status(), 'conflict');
        expect(await setup('cursor', exitCode: 1), 'conflict');
        expect(await config.readAsString(), invalid);
        expect(await adapter.exists(), false);
      }
    });

    test('refuses linked adapter targets during update', () async {
      await setup('cursor');
      await adapter.delete();
      final original = await config.readAsString();
      await Link(adapter.path).create(config.path);
      expect(await setup('--update-cursor', exitCode: 1), 'conflict');
      expect(await config.readAsString(), original);
      expect(await Link(adapter.path).exists(), true);
    });
  }, skip: !Platform.isMacOS);
}
