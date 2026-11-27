// Prospective safety proof only. No Studio UI route or Process.start.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/script_studio/infrastructure/codex_executable.dart';

const isolatedMissingExecutables = <String>{
  '/Applications/ChatGPT.app/Contents/Resources/codex-cli/CodexCLI.app/Contents/MacOS/codex',
  '/Applications/Codex.app/Contents/Resources/codex-cli/CodexCLI.app/Contents/MacOS/codex',
  '/Applications/ChatGPT.app/Contents/Resources/codex',
  '/Applications/Codex.app/Contents/Resources/codex',
  '/opt/homebrew/bin/codex',
  '/usr/local/bin/codex',
};

class MissingExecutableFile implements File {
  MissingExecutableFile(this.path);
  @override
  final String path;
  @override
  Future<bool> exists() async => false;
  @override
  bool existsSync() => false;
  // Unexpected CLI-file access fails closed rather than touching an original.
  @override
  dynamic noSuchMethod(Invocation invocation) => throw StateError(
    'Unexpected blocked executable access: ${invocation.memberName}',
  );
}

final class MissingExecutablesOnly extends IOOverrides {
  final requests = <String>[];
  @override
  File createFile(String path) {
    if (isolatedMissingExecutables.contains(path)) {
      requests.add(path);
      return MissingExecutableFile(path);
    }
    // SDK IOOverrides.createFile directly constructs _File, avoiding recursion.
    return super.createFile(path);
  }
}

void main() {
  test(
    'exact six missing CLI paths; all other QA file IO remains native',
    () async {
      expect(codexExecutableCandidates().toSet(), isolatedMissingExecutables);
      expect(codexExecutableCandidates(), hasLength(6));
      final temp = await Directory.systemTemp.createTemp(
        'mbsketch-script-safety-',
      );
      addTearDown(() => temp.delete(recursive: true));
      final before = IOOverrides.current;
      final host = MissingExecutablesOnly();
      await IOOverrides.runWithIOOverrides(() async {
        expect(await findCodexExecutable(codexExecutableCandidates()), isNull);
        expect(host.requests, codexExecutableCandidates());
        final file = File('${temp.path}/qa.txt');
        await file.writeAsString('isolated native IO');
        expect(await file.readAsString(), 'isolated native IO');
        expect(await file.exists(), isTrue);
        expect(await findCodexExecutable([file.path]), file.path);
        await file.delete();
        expect(await file.exists(), isFalse);
        expect(host.requests, hasLength(6));
      }, host);
      expect(identical(IOOverrides.current, before), isTrue);
    },
  );
}
