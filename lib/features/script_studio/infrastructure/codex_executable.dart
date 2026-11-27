import 'dart:io';

/// Desktop releases can bundle the CLI as a nested application. Keep the older
/// layouts and standalone installations working alongside the current layout.
List<String> codexExecutableCandidates({String? executable}) => [
  ?executable,
  '/Applications/ChatGPT.app/Contents/Resources/codex-cli/CodexCLI.app/Contents/MacOS/codex',
  '/Applications/Codex.app/Contents/Resources/codex-cli/CodexCLI.app/Contents/MacOS/codex',
  '/Applications/ChatGPT.app/Contents/Resources/codex',
  '/Applications/Codex.app/Contents/Resources/codex',
  '/opt/homebrew/bin/codex',
  '/usr/local/bin/codex',
];

Future<String?> findCodexExecutable(Iterable<String> candidates) async {
  for (final candidate in candidates) {
    if (await File(candidate).exists()) return candidate;
  }
  return null;
}
