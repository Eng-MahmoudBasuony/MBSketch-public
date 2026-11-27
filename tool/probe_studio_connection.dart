// Read-only protocol smoke test. Uses an isolated temporary Codex home and
// does not log in, send prompts, read the user's auth files or spend tokens.
import 'dart:io';

import 'package:mbsketch/features/script_studio/infrastructure/codex_rpc_client.dart';

Future<void> main() async {
  final home = await Directory.systemTemp.createTemp('mbsketch-studio-probe-');
  final rpc = CodexRpcClient(home: home);
  try {
    await rpc.connect();
    final account = await rpc.request('account/read', {'refreshToken': false});
    if (account['account'] != null) {
      throw StateError('Expected an isolated signed-out account');
    }
    stdout.writeln(
      'Script studio: Codex handshake and isolated account check passed.',
    );
  } finally {
    await rpc.close();
    await home.delete(recursive: true);
  }
}
