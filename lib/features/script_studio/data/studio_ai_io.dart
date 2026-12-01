import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import 'codex_rpc_client.dart';
import '../../../core/generation/contracts/studio_ai.dart';

Future<StudioAi> createStudioAi() async {
  final support = await getApplicationSupportDirectory();
  return LocalStudioAi(
    CodexRpcClient(home: Directory('${support.path}/Script Studio/codex')),
  );
}

class LocalStudioAi implements StudioAi, VisualStudioAi, ReferenceStudioAi {
  LocalStudioAi(this.rpc, {this.openLogin}) {
    _subscription = rpc.events.listen(_event);
  }
  final CodexRpc rpc;
  final Future<void> Function(Uri)? openLogin;
  final _accounts = StreamController<bool>.broadcast();
  @override
  Stream<bool> get accountChanges => _accounts.stream;
  late final StreamSubscription<Map<String, dynamic>> _subscription;
  String? _thread, _turn, _text;
  Completer<String>? _reply;
  bool _closed = false;
  int _epoch = 0;
  @override
  int inputTokens = 0;
  @override
  int outputTokens = 0;
  final Map<String, (int, int)> _usage = {};

  @override
  Future<StudioConnection> connect() async {
    await rpc.connect();
    final account = (await rpc.request('account/read', {
      'refreshToken': true,
    }))['account'];
    if (account is! Map || account['type'] != 'chatgpt') {
      return const StudioConnection();
    }
    final models = <dynamic>[];
    String? cursor;
    final seen = <String>{};
    do {
      final page = await rpc.request('model/list', {
        'includeHidden': false,
        'limit': 100,
        'cursor': ?cursor,
      });
      models.addAll(page['data'] as List? ?? []);
      cursor = page['nextCursor'] as String?;
      if (cursor != null && !seen.add(cursor)) {
        throw const CodexFailure('requestFailed');
      }
    } while (cursor != null);
    final names = [
      for (final m in models)
        if (m is Map && m['model'] is String && m['hidden'] != true)
          m['model'] as String,
    ];
    final defaultModel = models
        .whereType<Map>()
        .where((m) => m['isDefault'] == true)
        .firstOrNull?['model'];
    return StudioConnection(
      signedIn: true,
      models: List.unmodifiable(names.toSet()),
      email: account['email'] as String? ?? '',
      plan: account['planType'] as String? ?? '',
      efforts: Map.unmodifiable({
        for (final m in models.whereType<Map>())
          if (m['model'] is String)
            m['model'] as String: List<String>.unmodifiable({
              for (final e
                  in (m['supportedReasoningEfforts'] as List? ?? [])
                      .whereType<Map>())
                if (e['reasoningEffort'] is String)
                  e['reasoningEffort'] as String,
            }),
      }),
      defaultEfforts: Map.unmodifiable({
        for (final m in models.whereType<Map>())
          if (m['model'] is String && m['defaultReasoningEffort'] is String)
            m['model'] as String: m['defaultReasoningEffort'] as String,
      }),
      model: defaultModel is String && names.contains(defaultModel)
          ? defaultModel
          : names.firstOrNull ?? '',
    );
  }

  @override
  Future<void> login() async {
    await rpc.connect();
    final r = await rpc.request('account/login/start', {'type': 'chatgpt'});
    final uri = Uri.tryParse(r['authUrl'] as String? ?? '');
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.userInfo.isNotEmpty ||
        !{'auth.openai.com', 'chatgpt.com'}.contains(uri.host)) {
      throw const CodexFailure('loginFailed');
    }
    if (openLogin != null) {
      await openLogin!(uri);
      return;
    }
    final result = await Process.run(
      Platform.isMacOS
          ? '/usr/bin/open'
          : Platform.isWindows
          ? 'explorer'
          : 'xdg-open',
      [uri.toString()],
    );
    if (result.exitCode != 0) throw const CodexFailure('loginFailed');
  }

  @override
  Future<void> logout() async {
    await cancel();
    await rpc.request('account/logout', {});
  }

  Future<void> _checkAccount() async {
    final r = await rpc.request('account/read', {'refreshToken': true});
    final a = r['account'];
    if (a is! Map || a['type'] != 'chatgpt') {
      throw const CodexFailure('chatgptRequired');
    }
    final limits = await rpc.request('account/rateLimits/read', {});
    final byId = limits['rateLimitsByLimitId'];
    final bucket = byId is Map && byId['codex'] is Map
        ? byId['codex']
        : limits['rateLimits'];
    if (bucket is! Map) throw const CodexFailure('limitsUnknown');
    if (bucket['rateLimitReachedType'] != null) {
      throw const CodexFailure('limitReached');
    }
    var windows = 0;
    for (final k in ['primary', 'secondary']) {
      final w = bucket[k];
      if (w == null) continue;
      if (w is! Map || w['usedPercent'] is! num) {
        throw const CodexFailure('limitsUnknown');
      }
      final used = w['usedPercent'] as num;
      if (!used.isFinite || used < 0 || used > 100) {
        throw const CodexFailure('limitsUnknown');
      }
      if (used >= 100) throw const CodexFailure('limitReached');
      windows++;
    }
    if (windows == 0) throw const CodexFailure('limitsUnknown');
  }

  @override
  Future<Map<String, dynamic>> generateVisual({
    required String instructions,
    required String prompt,
    required Map<String, dynamic> schema,
    required String model,
    required Uint8List image,
  }) => generate(
    instructions: instructions,
    prompt: prompt,
    schema: schema,
    model: model,
    image: image,
  );

  @override
  Future<Map<String, dynamic>> generateReferences({
    required String instructions,
    required String prompt,
    required Map<String, dynamic> schema,
    required String model,
    required List<Uint8List> images,
    String effort = '',
  }) => _generateRequest(
    instructions: instructions,
    prompt: prompt,
    schema: schema,
    model: model,
    effort: effort,
    referenceImages: images,
  );

  @override
  Future<Map<String, dynamic>> generate({
    required String instructions,
    required String prompt,
    required Map<String, dynamic> schema,
    required String model,
    String effort = '',
    Uint8List? image,
    Duration responseTimeout = const Duration(minutes: 4),
  }) => _generateRequest(
    instructions: instructions,
    prompt: prompt,
    schema: schema,
    model: model,
    effort: effort,
    image: image,
    responseTimeout: responseTimeout,
  );

  Future<Map<String, dynamic>> _generateRequest({
    required String instructions,
    required String prompt,
    required Map<String, dynamic> schema,
    required String model,
    String effort = '',
    Uint8List? image,
    List<Uint8List> referenceImages = const [],
    Duration responseTimeout = const Duration(minutes: 4),
  }) async {
    if (_reply != null || _closed) throw const CodexFailure('requestFailed');
    final epoch = ++_epoch;
    await rpc.connect();
    await _checkAccount();
    if (epoch != _epoch || _closed) throw const CodexFailure('cancelled');
    final thread = await rpc.request('thread/start', {
      'model': model,
      'modelProvider': 'openai',
      'ephemeral': true,
      'sandbox': 'read-only',
      'approvalPolicy': 'untrusted',
      'baseInstructions': instructions,
      'developerInstructions': 'Return only structured JSON. Do not use tools, files, network, shell, apps or agents.',
      'config': {'web_search': 'disabled'},
    });
    if (epoch != _epoch || _closed) throw const CodexFailure('cancelled');
    _thread = (thread['thread'] as Map)['id'] as String;
    _text = null;
    final completion = Completer<String>();
    _reply = completion;
    unawaited(
      completion.future.then<void>(
        (_) {},
        onError: (Object _, StackTrace _) {},
      ),
    );
    try {
      final result = await rpc.request('turn/start', {
        'threadId': _thread,
        'model': model,
        'serviceTier': 'default',
        if (effort.isNotEmpty) 'effort': effort,
        'outputSchema': schema,
        'input': [
          {'type': 'text', 'text': prompt},
          for (final inputImage in [?image, ...referenceImages])
            {
              'type': 'image',
              'url': 'data:image/png;base64,${base64Encode(inputImage)}',
            },
        ],
      });
      _turn = (result['turn'] as Map)['id'] as String;
      if (epoch != _epoch || _closed) {
        await _interrupt();
        throw const CodexFailure('cancelled');
      }
      final text = await completion.future.timeout(responseTimeout);
      if (epoch != _epoch || _closed) throw const CodexFailure('cancelled');
      if (text.length > 500000) {
        throw const FormatException('Response too large');
      }
      return Map<String, dynamic>.from(jsonDecode(text) as Map);
    } catch (_) {
      await _interrupt();
      rethrow;
    } finally {
      if (identical(_reply, completion)) _reply = null;
      _thread = null;
      _turn = null;
    }
  }

  void _event(Map<String, dynamic> event) {
    final p = event['params'] is Map ? event['params'] as Map : const {};
    if (_closed) return;
    if (event['method'] == 'account/updated' ||
        event['method'] == 'account/login/completed') {
      _accounts.add(
        event['method'] != 'account/login/completed' || p['success'] == true,
      );
      return;
    }
    if (event['method'] == 'studio/disconnected') {
      if (_reply != null && !_reply!.isCompleted) {
        _reply!.completeError(const CodexFailure('connectionLost'));
      }
      return;
    }
    if (p['threadId'] != _thread || _thread == null) return;
    switch (event['method']) {
      case 'item/completed':
        final item = p['item'];
        if (item is Map &&
            item['type'] == 'agentMessage' &&
            item['text'] is String) {
          _text = item['text'] as String;
        }
      case 'turn/completed':
        if (_reply == null || _reply!.isCompleted) return;
        final turn = p['turn'];
        if (turn is Map && turn['status'] == 'completed' && _text != null) {
          _reply!.complete(_text);
        } else {
          _reply!.completeError(
            CodexFailure(codexFailureCode(turn is Map ? turn['error'] : null)),
          );
        }
      case 'thread/tokenUsage/updated':
        final total = p['tokenUsage'] is Map ? p['tokenUsage']['total'] : null;
        if (total is Map) {
          _usage[_thread!] = (
            (total['inputTokens'] as num?)?.toInt() ?? 0,
            (total['outputTokens'] as num?)?.toInt() ?? 0,
          );
          inputTokens = _usage.values.fold(0, (v, u) => v + u.$1);
          outputTokens = _usage.values.fold(0, (v, u) => v + u.$2);
        }
    }
  }

  Future<void> _interrupt() async {
    final thread = _thread, turn = _turn;
    if (thread != null && turn != null) {
      try {
        await rpc.request('turn/interrupt', {
          'threadId': thread,
          'turnId': turn,
        });
      } catch (_) {
        /* Process close remains available. */
      }
    }
  }

  @override
  Future<void> cancel() async {
    _epoch++;
    if (_reply != null && !_reply!.isCompleted) {
      _reply!.completeError(const CodexFailure('cancelled'));
    }
    await _interrupt();
  }

  @override
  Future<void> close() async {
    _closed = true;
    await cancel();
    await _subscription.cancel();
    await rpc.close();
    await _accounts.close();
  }
}
