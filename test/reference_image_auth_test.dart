import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/reference_studio/reference_cubit.dart';
import 'package:mbsketch/features/reference_studio/reference_image_ai.dart';
import 'package:mbsketch/features/reference_studio/reference_image_ai_io.dart';
import 'package:mbsketch/features/script_studio/infrastructure/codex_auth_failure.dart';
import 'package:mbsketch/features/script_studio/infrastructure/codex_rpc_client.dart';
import 'package:mbsketch/l10n/app_strings.dart';

import 'reference_studio_test.dart' show png, MemoryReferenceRepository;
import 'script_studio_rpc_test.dart' show FakeRpc;
import 'script_studio_test.dart' show FakeStudioAi;

class RecoveryRpc extends FakeRpc {
  RecoveryRpc(this.bytes, this.outcomes);
  final Uint8List bytes;
  final List<String> outcomes;
  int turns = 0, closes = 0;
  Completer<void>? refreshGate, reconnectGate;
  final refreshing = Completer<void>(), reconnecting = Completer<void>();
  bool refreshRejected = false;

  @override
  Future<void> close() async {
    closes++;
    if (!reconnecting.isCompleted) reconnecting.complete();
    await reconnectGate?.future;
  }

  @override
  Future<Map<String, dynamic>> request(
    String method,
    Map<String, dynamic> params,
  ) async {
    if (method == 'account/read') {
      if (!refreshing.isCompleted) refreshing.complete();
      await refreshGate?.future;
      if (refreshRejected) throw const CodexFailure('authenticationRejected');
    }
    if (method == 'modelProvider/capabilities/read') {
      return {'imageGeneration': true};
    }
    if (method != 'turn/start') return super.request(method, params);
    calls.add((method, params));
    final outcome = outcomes[turns++];
    scheduleMicrotask(() {
      if (['auth', 'auth-success', 'unrelated'].contains(outcome)) {
        controller.add({
          'method': 'studio/imageAuthFailed',
          'params': {
            'threadId': outcome == 'unrelated'
                ? 'other-thread'
                : params['threadId'],
          },
        });
      }
      if (outcome == 'success' ||
          outcome == 'auth-success' ||
          outcome == 'quota') {
        controller.add({
          'method': 'item/completed',
          'params': {
            'threadId': params['threadId'],
            'item': {
              'type': 'imageGeneration',
              if (outcome != 'quota') 'result': base64Encode(bytes),
              if (outcome == 'quota') 'failure': {'type': 'usageLimitExceeded'},
            },
          },
        });
      }
      if (outcome == 'late-auth') {
        Timer(const Duration(milliseconds: 10), () {
          controller.add({
            'method': 'studio/imageAuthFailed',
            'params': {'threadId': params['threadId']},
          });
        });
      }
      controller.add({
        'method': 'turn/completed',
        'params': {
          'threadId': params['threadId'],
          'turn': {
            'status': 'completed',
            if (outcome == 'structured-auth')
              'error': {'message': 'http 401 Unauthorized: invalid_api_key'},
          },
        },
      });
    });
    return {
      'turn': {'id': 'turn-$turns'},
    };
  }
}

void main() {
  late Directory home;
  late Uint8List bytes;
  setUp(() async {
    home = await Directory.systemTemp.createTemp('image-auth-test');
    bytes = await png(const Color(0xff123456));
  });
  tearDown(() async => home.delete(recursive: true));

  CodexReferenceImageAi create(RecoveryRpc rpc) {
    final ai = CodexReferenceImageAi(rpc, home: home);
    addTearDown(() async {
      await ai.close();
      await rpc.controller.close();
    });
    return ai;
  }

  Future<Uint8List> generate(CodexReferenceImageAi ai) => ai.generate(
    model: 'test',
    prompt: 'Draw this subject',
    reference: bytes,
    target: bytes,
  );
  Matcher failure(ReferenceImageFailureCode code) =>
      throwsA(isA<ReferenceImageFailure>().having((e) => e.code, 'code', code));

  test('auth diagnostics are scoped to image tool and thread, never expose the diagnostic', () {
    for (final id in ['thread.id=abc-123 ', 'thread.id="abc-123" ']) {
      expect(
        imageAuthFailureThread(
          '${id}error=image generation failed: http 401 Unauthorized {"code":"invalid_api_key","message":"secret-credential"}',
        ),
        'abc-123',
      );
    }
    expect(
      imageAuthFailureThread(
        'thread.id=abc image generation failed: network unavailable',
      ),
      isNull,
    );
    expect(
      imageAuthFailureThread(
        'thread.id=abc other tool failed: invalid_api_key',
      ),
      isNull,
    );
    expect(
      imageAuthFailureThread('image generation failed: invalid_api_key'),
      isNull,
    );
    expect(
      imageAuthFailureThread(
        'thread.id=abc image generation failed: invalid_api_key ${'x' * 8192}',
      ),
      isNull,
    );
    expect(
      isCodexAuthRejection({
        'error': {'code': 'invalid_api_key'},
      }),
      isTrue,
    );
    expect(isCodexAuthRejection({'code': 'rate_limit_exceeded'}), isFalse);
  });

  test('real RPC transport emits only a scoped auth signal and reconnects without deleting credentials', () async {
    final executable = File('${home.path}/fake-codex');
    await executable.writeAsString(r'''#!/usr/bin/python3
import json, sys
for line in sys.stdin:
    request = json.loads(line)
    if 'id' not in request:
        continue
    if request['method'] == 'diagnostic':
        print('thread.id=thread-123 error=image generation failed: http 401 Unauthorized invalid_api_key private-test-credential', file=sys.stderr, flush=True)
    if request['method'] == 'reject':
        response = {'error': {'code': -1, 'message': 'invalid_api_key private-test-credential'}}
    else:
        response = {'result': {}}
    print(json.dumps({'id': request['id'], **response}), flush=True)
''');
    final chmod = await Process.run('chmod', ['+x', executable.path]);
    expect(chmod.exitCode, 0);
    final credentials = File('${home.path}/auth.json');
    await credentials.writeAsString('test sentinel; never delete on recovery');
    final rpc = CodexRpcClient(
      home: home,
      executable: executable.path,
      imageGeneration: true,
    );
    addTearDown(rpc.close);
    await rpc.connect();
    final event = rpc.events.firstWhere(
      (e) => e['method'] == 'studio/imageAuthFailed',
    );
    await rpc.request('diagnostic', {});
    expect(await event.timeout(const Duration(seconds: 5)), {
      'method': 'studio/imageAuthFailed',
      'params': {'threadId': 'thread-123'},
    });
    await expectLater(
      rpc.request('reject', {}),
      throwsA(
        isA<CodexFailure>().having(
          (e) => e.code,
          'code',
          'authenticationRejected',
        ),
      ),
    );
    await rpc.close();
    await rpc.connect();
    expect(await rpc.request('still-connected', {}), isEmpty);
    expect(
      await credentials.readAsString(),
      'test sentinel; never delete on recovery',
    );
  });

  for (final first in ['auth', 'structured-auth', 'late-auth']) {
    test(
      '$first refreshes and retries once with identical images and prompt without logout',
      () async {
        final rpc = RecoveryRpc(bytes, [first, 'success']);
        final ai = create(rpc);
        expect(await generate(ai), bytes);
        expect(rpc.turns, 2);
        expect(rpc.closes, 1);
        final turns = rpc.calls.where((c) => c.$1 == 'turn/start').toList();
        expect(turns[0].$2['input'], turns[1].$2['input']);
        expect(turns[0].$2['model'], turns[1].$2['model']);
        final accounts = rpc.calls
            .where((c) => c.$1 == 'account/read')
            .toList();
        expect(accounts.length, 2);
        expect(accounts.every((c) => c.$2['refreshToken'] == true), isTrue);
        expect(rpc.calls.any((c) => c.$1 == 'account/logout'), isFalse);
        expect(rpc.signedIn, isTrue);
      },
    );
  }

  test('persistent rejection stops after one retry and permits a later manual request', () async {
    final rpc = RecoveryRpc(bytes, ['auth', 'auth', 'success']);
    final ai = create(rpc);
    await expectLater(
      generate(ai),
      failure(ReferenceImageFailureCode.authenticationRejected),
    );
    expect(rpc.turns, 2);
    expect(rpc.closes, 1);
    expect(rpc.signedIn, isTrue);
    expect(await generate(ai), bytes);
    expect(rpc.turns, 3);
  });

  for (final outcome in [
    'success',
    'auth-success',
    'quota',
    'network',
    'unrelated',
  ]) {
    test('$outcome never triggers duplicate generation or logout', () async {
      final rpc = RecoveryRpc(bytes, [outcome]);
      final ai = create(rpc);
      if (outcome == 'success' || outcome == 'auth-success') {
        expect(await generate(ai), bytes);
      } else if (outcome == 'quota') {
        await expectLater(
          generate(ai),
          failure(ReferenceImageFailureCode.usageLimit),
        );
      } else {
        await expectLater(
          generate(ai),
          throwsA(
            isA<CodexFailure>().having(
              (e) => e.code,
              'safe code',
              'requestFailed',
            ),
          ),
        );
      }
      expect(rpc.turns, 1);
      expect(rpc.closes, 0);
      expect(rpc.calls.any((c) => c.$1 == 'account/logout'), isFalse);
    });
  }

  for (final rejected in [false, true]) {
    test(
      'missing account or rejected refresh asks for sign-in without image retry ($rejected)',
      () async {
        final rpc = RecoveryRpc(bytes, [])
          ..signedIn = false
          ..refreshRejected = rejected;
        await expectLater(
          generate(create(rpc)),
          failure(ReferenceImageFailureCode.signInRequired),
        );
        expect(rpc.turns, 0);
        expect(rpc.closes, 0);
        expect(rpc.calls.any((c) => c.$1 == 'account/logout'), isFalse);
      },
    );
  }

  test('cancel during refresh prevents generation and preflight rejects concurrent requests', () async {
    final rpc = RecoveryRpc(bytes, [])..refreshGate = Completer<void>();
    final ai = create(rpc);
    final request = expectLater(generate(ai), throwsStateError);
    await rpc.refreshing.future;
    await expectLater(generate(ai), throwsStateError);
    await ai.cancel();
    rpc.refreshGate!.complete();
    await request;
    expect(rpc.turns, 0);
    expect(rpc.calls.any((c) => c.$1 == 'thread/start'), isFalse);
  });

  test('cancel during reconnect prevents automatic retry', () async {
    final rpc = RecoveryRpc(bytes, ['auth'])..reconnectGate = Completer<void>();
    final ai = create(rpc);
    final request = expectLater(generate(ai), throwsStateError);
    await rpc.reconnecting.future;
    await ai.cancel();
    rpc.reconnectGate!.complete();
    await request;
    expect(rpc.turns, 1);
  });

  test(
    'authentication errors preserve reference artwork and have Arabic messages',
    () async {
      final rpc = RecoveryRpc(bytes, []);
      final ai = create(rpc);
      final repository = MemoryReferenceRepository();
      final cubit = ReferenceCubit(
        projectId: 'saved',
        repository: repository,
        images: ai,
        planner: FakeStudioAi(),
        model: 'test',
      );
      await cubit.setReference('Saved reference', bytes);
      final before = cubit.state.document.toJson();
      for (final code in ReferenceImageFailureCode.values) {
        await cubit.run(() async => throw ReferenceImageFailure(code));
        expect(cubit.state.document.toJson(), before);
        expect(repository.doc!.toJson(), before);
        expect(cubit.state.busy, isFalse);
        expect(arabicStrings[cubit.state.message], isNotEmpty);
        expect(cubit.state.message, isNot(contains('invalid_api_key')));
      }
      await cubit.close();
    },
  );
}
