import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/script_studio/infrastructure/codex_rpc_client.dart';

/// A local protocol host: no account, actual Codex executable or network access.
class _RpcHost {
  _RpcHost(this.root, this.executable);
  final Directory root;
  final File executable;
  File get initialized => File('${root.path}/initialized');
  File get hold => File('${root.path}/hold');
  File get starts => File('${root.path}/starts');
  CodexRpcClient client() => CodexRpcClient(
    home: Directory('${root.path}/home'),
    executable: executable.path,
  );
  static Future<_RpcHost> create() async {
    final root = await Directory.systemTemp.createTemp(
      'mbsketch-rpc-lifecycle-',
    );
    final executable = File('${root.path}/fake-codex');
    await executable.writeAsString('''#!/usr/bin/env python3
import json,os,pathlib,sys,time
root=pathlib.Path(__file__).parent
with (root/'starts').open('a') as starts: starts.write(str(os.getpid())+'\\n')
for line in sys.stdin:
    request=json.loads(line)
    if request.get('method')=='disconnect': sys.exit(0)
    if request.get('method')=='initialize':
        (root/'initialized').write_text('ready')
        while (root/'hold').exists(): time.sleep(.01)
    if 'id' in request:
        print(json.dumps({'id':request['id'],'result':{'alive':True}}),flush=True)
''');
    final result = await Process.run('chmod', ['+x', executable.path]);
    expect(result.exitCode, 0);
    return _RpcHost(root, executable);
  }

  Future<void> waitForInitialization() async {
    final deadline = DateTime.now().add(const Duration(seconds: 5));
    while (!await initialized.exists() && DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(await initialized.exists(), true);
  }
}

void main() {
  test(
    'close invalidates pending startup and explicit reconnect still works',
    () async {
      final host = await _RpcHost.create();
      // Construct separately to keep the helper's process ownership explicit.
      final rpc = host.client();
      try {
        final startup = rpc.connect();
        final rejected = expectLater(startup, throwsA(isA<CodexFailure>()));
        await rpc.close();
        await rejected;
        expect(await host.starts.exists(), false);
        await rpc.connect();
        expect((await rpc.request('probe', {}))['alive'], true);
        await rpc.close();
        await expectLater(
          rpc.request('probe', {}),
          throwsA(isA<CodexFailure>()),
        );
        await rpc.connect();
        expect((await host.starts.readAsLines()).length, 2);
      } finally {
        await rpc.close();
        await host.root.delete(recursive: true);
      }
    },
  );
  test(
    'close during initialization drains the pending request and is idempotent',
    () async {
      final host = await _RpcHost.create();
      final rpc = host.client();
      try {
        await host.hold.writeAsString('hold initialization');
        final startup = rpc.connect();
        final rejected = expectLater(startup, throwsA(isA<CodexFailure>()));
        await host.waitForInitialization();
        final closing = rpc.close();
        expect(rpc.close(), same(closing));
        await closing;
        await rejected;
        await host.hold.delete();
        await rpc.connect();
        expect((await rpc.request('probe', {}))['alive'], true);
      } finally {
        await rpc.close();
        await host.root.delete(recursive: true);
      }
    },
  );
  test(
    'a failed filesystem preparation can retry without caching the error',
    () async {
      final host = await _RpcHost.create();
      final rpc = host.client();
      try {
        final blocked = File('${host.root.path}/home');
        await blocked.writeAsString('blocked');
        await expectLater(rpc.connect(), throwsA(isA<FileSystemException>()));
        await blocked.delete();
        await rpc.connect();
        expect((await rpc.request('probe', {}))['alive'], true);
      } finally {
        await rpc.close();
        await host.root.delete(recursive: true);
      }
    },
  );
  test(
    'server disconnect cleanup completes before a replacement connection',
    () async {
      final host = await _RpcHost.create();
      final rpc = host.client();
      try {
        await rpc.connect();
        await expectLater(
          rpc.request('disconnect', {}),
          throwsA(isA<CodexFailure>()),
        );
        await rpc.connect();
        expect((await rpc.request('probe', {}))['alive'], true);
        expect((await host.starts.readAsLines()).length, 2);
      } finally {
        await rpc.close();
        await host.root.delete(recursive: true);
      }
    },
  );
  test(
    'connect called during close waits for shutdown before starting again',
    () async {
      final host = await _RpcHost.create();
      final rpc = host.client();
      try {
        await host.hold.writeAsString('hold initialization');
        final startup = rpc.connect();
        final rejected = expectLater(startup, throwsA(isA<CodexFailure>()));
        await host.waitForInitialization();
        final closing = rpc.close();
        final reconnecting = rpc.connect();
        await closing;
        await rejected;
        await host.hold.delete();
        await reconnecting;
        expect((await rpc.request('probe', {}))['alive'], true);
      } finally {
        await rpc.close();
        await host.root.delete(recursive: true);
      }
    },
  );
}
