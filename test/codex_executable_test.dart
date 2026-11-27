import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/script_studio/infrastructure/codex_executable.dart';

void main() {
  test(
    'current desktop layouts coexist with legacy and standalone locations',
    () {
      final paths = codexExecutableCandidates(executable: '/custom/codex');
      expect(paths.first, '/custom/codex');
      expect(
        paths,
        containsAll([
          '/Applications/ChatGPT.app/Contents/Resources/codex-cli/CodexCLI.app/Contents/MacOS/codex',
          '/Applications/Codex.app/Contents/Resources/codex-cli/CodexCLI.app/Contents/MacOS/codex',
          '/Applications/ChatGPT.app/Contents/Resources/codex',
          '/Applications/Codex.app/Contents/Resources/codex',
          '/opt/homebrew/bin/codex',
          '/usr/local/bin/codex',
        ]),
      );
      expect(codexExecutableCandidates().length, paths.length - 1);
    },
  );

  test('discovers nested application, preserves override and old fallback', () async {
    final dir = await Directory.systemTemp.createTemp('mbsketch-discovery-');
    addTearDown(() => dir.delete(recursive: true));
    final nested = File(
      '${dir.path}/ChatGPT.app/Contents/Resources/codex-cli/CodexCLI.app/Contents/MacOS/codex',
    );
    final legacy = File('${dir.path}/legacy/codex');
    final custom = File('${dir.path}/custom/codex');
    for (final file in [nested, legacy, custom]) {
      await file.parent.create(recursive: true);
      await file.writeAsString('test fixture');
    }
    expect(
      await findCodexExecutable([custom.path, nested.path, legacy.path]),
      custom.path,
    );
    expect(
      await findCodexExecutable([
        '${dir.path}/missing',
        nested.path,
        legacy.path,
      ]),
      nested.path,
    );
    await nested.delete();
    expect(await findCodexExecutable([nested.path, legacy.path]), legacy.path);
    expect(await findCodexExecutable([nested.path, dir.path]), isNull);
  });
}
