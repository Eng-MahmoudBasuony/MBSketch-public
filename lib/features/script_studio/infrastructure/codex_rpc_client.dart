import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'codex_executable.dart';
import 'codex_auth_failure.dart';
import 'codex_failure.dart';
export 'codex_failure.dart';

abstract interface class CodexRpc {
  Stream<Map<String, dynamic>> get events;
  Future<void> connect();
  Future<Map<String, dynamic>> request(
    String method,
    Map<String, dynamic> params,
  );
  Future<void> close();
}

/// A dedicated Codex process, config, and login owned by MBSketch. Never reads
/// the desktop client's auth files or inherits an API key/provider override.
class CodexRpcClient implements CodexRpc {
  CodexRpcClient({
    required this.home,
    this.executable,
    this.imageGeneration = false,
  });
  final bool imageGeneration;
  final Directory home;
  final String? executable;
  Process? _process;
  Future<void>? _connecting;
  var _nextId = 0;
  final _pending = <int, Completer<Map<String, dynamic>>>{};
  final _events = StreamController<Map<String, dynamic>>.broadcast();
  final _subscriptions = <StreamSubscription<dynamic>>[];
  @override
  Stream<Map<String, dynamic>> get events => _events.stream;

  @override
  Future<void> connect() => _connecting ??= _start();

  Future<void> _start() async {
    await home.create(recursive: true);
    final resolvedExecutable = await findCodexExecutable(
      codexExecutableCandidates(executable: executable),
    );
    if (resolvedExecutable == null) {
      _connecting = null;
      throw const CodexFailure('codexMissing');
    }
    final environment = Map<String, String>.from(Platform.environment)
      ..removeWhere(
        (key, _) => key.startsWith('OPENAI_') || key.startsWith('CODEX_'),
      );
    environment['CODEX_HOME'] = home.path;
    try {
      final process = await Process.start(
        resolvedExecutable,
        [
          '-c',
          'forced_login_method="chatgpt"',
          '-c',
          'cli_auth_credentials_store="file"',
          '-c',
          'model_provider="openai"',
          '-c',
          'web_search="disabled"',
          for (final feature in [
            'shell_tool',
            'unified_exec',
            'apps',
            'browser_use',
            'computer_use',
            'multi_agent',
            'hooks',
            'skill_search',
            'view_image',
            'memories',
          ]) ...['-c', 'features.$feature=false'],
          '-c',
          'features.image_generation=$imageGeneration',
          '-c',
          'features.code_mode_host=$imageGeneration',
          'app-server',
          '--listen',
          'stdio://',
        ],
        workingDirectory: home.path,
        environment: environment,
        includeParentEnvironment: false,
      );
      _process = process;
      _subscriptions.add(
        process.stdout
            .transform(utf8.decoder)
            .transform(const LineSplitter())
            .listen(
              _onLine,
              onError: (_) => _disconnected(process),
              onDone: () => _disconnected(process),
            ),
      );
      // Only a scoped, typed image-auth signal leaves the diagnostic stream.
      // Raw messages (which can contain credentials) are never retained/logged.
      _subscriptions.add(
        process.stderr
            .transform(const Utf8Decoder(allowMalformed: true))
            .transform(const LineSplitter())
            .listen((line) {
              if (!imageGeneration || !identical(_process, process)) return;
              final thread = imageAuthFailureThread(line);
              if (thread != null && !_events.isClosed) {
                _events.add({
                  'method': 'studio/imageAuthFailed',
                  'params': {'threadId': thread},
                });
              }
            }),
      );
      await request('initialize', {
        'clientInfo': {
          'name': 'mbsketch_studio',
          'title': 'MBSketch Studio',
          'version': '1.0',
        },
        'capabilities': {'experimentalApi': imageGeneration},
      });
      _send({'method': 'initialized', 'params': <String, dynamic>{}});
    } catch (_) {
      await _stop();
      _connecting = null;
      rethrow;
    }
  }

  void _disconnected(Process process) {
    if (!identical(_process, process)) return;
    _process = null;
    _connecting = null;
    process.kill();
    _failPending('connectionLost');
  }

  void _onLine(String line) {
    try {
      final value = jsonDecode(line);
      if (value is! Map<String, dynamic>) return;
      final id = value['id'];
      if (value.containsKey('method')) {
        if (id != null) {
          // This integration only accepts a declarative plan. It never grants
          // command, file, tool, permission, or account mutation requests.
          _send({
            'id': id,
            'error': {'code': -32601, 'message': 'Unsupported client request'},
          });
        } else if (!_events.isClosed) {
          _events.add(value);
        }
      } else if (id is int) {
        final pending = _pending.remove(id);
        if (pending == null) return;
        if (value.containsKey('error')) {
          pending.completeError(CodexFailure(codexFailureCode(value['error'])));
        } else {
          final result = value['result'];
          pending.complete(
            result is Map ? Map<String, dynamic>.from(result) : {},
          );
        }
      }
    } on FormatException {
      /* Non-protocol diagnostics must not reach the UI. */
    }
  }

  void _send(Map<String, dynamic> value) {
    final process = _process;
    if (process == null) throw const CodexFailure('connectionLost');
    process.stdin.writeln(jsonEncode(value));
  }

  @override
  Future<Map<String, dynamic>> request(
    String method,
    Map<String, dynamic> params,
  ) async {
    final id = ++_nextId;
    final completer = Completer<Map<String, dynamic>>();
    _pending[id] = completer;
    try {
      _send({'id': id, 'method': method, 'params': params});
      return await completer.future.timeout(
        const Duration(seconds: 30),
        onTimeout: () => throw const CodexFailure('timeout'),
      );
    } finally {
      _pending.remove(id);
    }
  }

  void _failPending(String reason) {
    for (final value in _pending.values) {
      if (!value.isCompleted) value.completeError(CodexFailure(reason));
    }
    _pending.clear();
    if (!_events.isClosed) _events.add({'method': 'studio/disconnected'});
  }

  Future<void> _stop() async {
    final process = _process;
    _process = null;
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    _subscriptions.clear();
    _failPending('connectionLost');
    if (process != null) {
      process.kill();
      try {
        await process.exitCode.timeout(const Duration(seconds: 2));
      } on TimeoutException {
        process.kill(ProcessSignal.sigkill);
      }
    }
  }

  @override
  Future<void> close() async {
    await _stop();
    _connecting = null;
  }
}
