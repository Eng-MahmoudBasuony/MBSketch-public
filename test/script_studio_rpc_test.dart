import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/script_studio/infrastructure/codex_rpc_client.dart';
import 'package:mbsketch/features/script_studio/infrastructure/studio_ai_io.dart';

class FakeRpc implements CodexRpc {
  final controller = StreamController<Map<String, dynamic>>.broadcast();
  final calls = <(String, Map<String, dynamic>)>[];
  bool signedIn = true, limited = false, unknown = false, finish = true;
  int sequence = 0;
  @override
  Stream<Map<String, dynamic>> get events => controller.stream;
  @override
  Future<void> connect() async {}
  @override
  Future<void> close() async => controller.close();
  @override
  Future<Map<String, dynamic>> request(
    String method,
    Map<String, dynamic> params,
  ) async {
    calls.add((method, params));
    switch (method) {
      case 'account/read':
        return {
          'account': signedIn
              ? {
                  'type': 'chatgpt',
                  'email': 'artist@example.com',
                  'planType': 'plus',
                }
              : {'type': 'apiKey'},
        };
      case 'account/login/start':
        return {
          'loginId': 'login',
          'authUrl': 'https://auth.openai.com/example',
        };
      case 'account/logout':
        signedIn = false;
        controller.add({
          'method': 'account/updated',
          'params': {'authMode': null},
        });
        return {};
      case 'account/rateLimits/read':
        return unknown
            ? {}
            : {
                'rateLimits': {
                  'primary': {'usedPercent': limited ? 100 : 20},
                },
              };
      case 'model/list':
        return {
          'data': [
            {
              'model': 'test',
              'isDefault': true,
              'defaultReasoningEffort': 'low',
              'supportedReasoningEfforts': [
                {'reasoningEffort': 'low'},
                {'reasoningEffort': 'high'},
              ],
            },
          ],
        };
      case 'thread/start':
        return {
          'thread': {'id': 'thread-${++sequence}'},
        };
      case 'turn/start':
        final thread = params['threadId'];
        if (finish) {
          scheduleMicrotask(() {
            controller.add({
              'method': 'item/completed',
              'params': {
                'threadId': 'unrelated',
                'item': {'type': 'agentMessage', 'text': 'wrong'},
              },
            });
            controller.add({
              'method': 'item/completed',
              'params': {
                'threadId': thread,
                'item': {'type': 'agentMessage', 'text': '{"ok":true}'},
              },
            });
            controller.add({
              'method': 'thread/tokenUsage/updated',
              'params': {
                'threadId': thread,
                'tokenUsage': {
                  'total': {'inputTokens': 10, 'outputTokens': 5},
                },
              },
            });
            controller.add({
              'method': 'turn/completed',
              'params': {
                'threadId': thread,
                'turn': {'id': 'turn', 'status': 'completed'},
              },
            });
          });
        }
        return {
          'turn': {'id': 'turn'},
        };
      case 'turn/interrupt':
        return {};
      default:
        throw StateError(method);
    }
  }
}

void main() {
  test('optional vision input is forwarded while ordinary text planning stays text-only', () async {
    final rpc = FakeRpc();
    final vision = LocalStudioAi(rpc);
    await vision.generate(
      instructions: 'Inspect regions',
      prompt: 'Regions',
      schema: {'type': 'object'},
      model: 'test',
      image: Uint8List.fromList([1, 2, 3]),
    );
    var input =
        rpc.calls.lastWhere((c) => c.$1 == 'turn/start').$2['input'] as List;
    expect(input.length, 2);
    expect(input.last['type'], 'image');
    expect(input.last['url'], 'data:image/png;base64,AQID');
    await vision.generate(
      instructions: 'Plan',
      prompt: 'Script',
      schema: {'type': 'object'},
      model: 'test',
    );
    input =
        rpc.calls.lastWhere((c) => c.$1 == 'turn/start').$2['input'] as List;
    expect(input.length, 1);
    expect(input.single['type'], 'text');
    await vision.close();
  });

  test('account notifications work outside turns; identity, effort and explicit logout use protocol', () async {
    final rpc = FakeRpc();
    Uri? opened;
    final ai = LocalStudioAi(
      rpc,
      openLogin: (uri) async {
        opened = uri;
      },
    );
    final events = <bool>[];
    final subscription = ai.accountChanges.listen(events.add);
    final connection = await ai.connect();
    expect(connection.email, 'artist@example.com');
    expect(connection.plan, 'plus');
    expect(connection.efforts['test'], ['low', 'high']);
    expect(connection.defaultEfforts['test'], 'low');
    await ai.login();
    expect(opened?.host, 'auth.openai.com');
    rpc.controller.add({
      'method': 'account/login/completed',
      'params': {'success': true},
    });
    rpc.controller.add({
      'method': 'account/login/completed',
      'params': {'success': false},
    });
    await Future<void>.delayed(Duration.zero);
    expect(events, [true, false]);
    await ai.generate(
      instructions: '',
      prompt: '',
      schema: {},
      model: 'test',
      effort: 'high',
    );
    expect(
      rpc.calls.lastWhere((c) => c.$1 == 'turn/start').$2['effort'],
      'high',
    );
    await ai.logout();
    expect((await ai.connect()).signedIn, false);
    await subscription.cancel();
    await ai.close();
    expect(rpc.calls.where((c) => c.$1 == 'account/logout').length, 1);
  });
  test(
    'closing a connection retains authentication without sending logout',
    () async {
      final rpc = FakeRpc();
      final ai = LocalStudioAi(rpc);
      await ai.connect();
      await ai.close();
      expect(rpc.signedIn, true);
      expect(rpc.calls.any((c) => c.$1 == 'account/logout'), false);
    },
  );

  test('protocol checks account and limits before inference, rejects unrelated events, accumulates usage', () async {
    final rpc = FakeRpc();
    final ai = LocalStudioAi(rpc);
    addTearDown(ai.close);
    expect((await ai.connect()).signedIn, isTrue);
    for (var i = 0; i < 2; i++) {
      expect(
        await ai.generate(
          instructions: 'JSON only',
          prompt: 'example',
          schema: {'type': 'object'},
          model: 'test',
        ),
        {'ok': true},
      );
    }
    expect(ai.inputTokens, 20);
    expect(ai.outputTokens, 10);
    final starts = rpc.calls.where((c) => c.$1 == 'thread/start');
    expect(
      starts.every(
        (c) => c.$2['sandbox'] == 'read-only' && c.$2['ephemeral'] == true,
      ),
      isTrue,
    );
    rpc.limited = true;
    await expectLater(
      ai.generate(instructions: '', prompt: '', schema: {}, model: 'test'),
      throwsA(isA<CodexFailure>()),
    );
    expect(rpc.calls.where((c) => c.$1 == 'turn/start').length, 2);
    rpc.limited = false;
    rpc.unknown = true;
    await expectLater(
      ai.generate(instructions: '', prompt: '', schema: {}, model: 'test'),
      throwsA(isA<CodexFailure>()),
    );
    rpc.unknown = false;
    rpc.signedIn = false;
    await expectLater(
      ai.generate(instructions: '', prompt: '', schema: {}, model: 'test'),
      throwsA(isA<CodexFailure>()),
    );
    expect(rpc.calls.where((c) => c.$1 == 'turn/start').length, 2);
  });
  test('cancel interrupts active turn and permits a clean retry', () async {
    final rpc = FakeRpc()..finish = false;
    final ai = LocalStudioAi(rpc);
    addTearDown(ai.close);
    final pending = ai.generate(
      instructions: '',
      prompt: '',
      schema: {},
      model: 'test',
    );
    final assertion = expectLater(pending, throwsA(isA<CodexFailure>()));
    await Future<void>.delayed(Duration.zero);
    await ai.cancel();
    await assertion;
    expect(rpc.calls.any((c) => c.$1 == 'turn/interrupt'), isTrue);
    rpc.finish = true;
    expect(
      await ai.generate(
        instructions: '',
        prompt: '',
        schema: {},
        model: 'test',
      ),
      {'ok': true},
    );
  });
}
