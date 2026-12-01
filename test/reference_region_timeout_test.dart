import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/reference_studio/application/reference_cubit.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_document.dart';
import 'package:mbsketch/core/generation/contracts/reference_image_ai.dart';
import 'package:mbsketch/features/reference_studio/data/reference_image_ai_io.dart';
import 'package:mbsketch/features/script_studio/data/studio_ai_io.dart';
import 'package:mbsketch/features/script_studio/data/codex_rpc_client.dart';
import 'package:mbsketch/l10n/app_strings.dart';

import 'script_studio_rpc_test.dart' show FakeRpc;
import 'script_studio_test.dart' show FakeStudioAi;
import 'reference_studio_test.dart' show png, MemoryReferenceRepository;

void main() {
  testWidgets(
    'detailed region response can finish after four minutes without changing input or contour detail',
    (tester) async {
      final rpc = FakeRpc()..finish = false;
      final segmenter = LocalStudioAi(rpc);
      final ai = CodexReferenceImageAi(
        FakeRpc(),
        home: Directory.systemTemp,
        segmenter: segmenter,
      );
      Object? error;
      List<Map<String, dynamic>>? result;
      final request = ai
          .regions(model: 'test', image: Uint8List.fromList([1, 2, 3]))
          .then<void>(
            (value) => result = value,
            onError: (Object value) => error = value,
          );
      await tester.pump();
      expect(rpc.calls.last.$1, 'turn/start');
      await tester.pump(const Duration(minutes: 5));
      expect(result, isNull);
      expect(error, isNull);
      expect(rpc.calls.where((c) => c.$1 == 'turn/interrupt'), isEmpty);
      final input =
          rpc.calls.lastWhere((c) => c.$1 == 'turn/start').$2['input'] as List;
      expect(input.last['url'], 'data:image/png;base64,AQID');
      final contours = [
        [
          [0.0, 0.0],
          [1.0, 0.0],
          [1.0, 1.0],
          [0.0, 1.0],
        ],
      ];
      final parts = [
        for (var i = 0; i < 2; i++)
          {
            'name': 'Element $i',
            'x': i * .5,
            'y': 0,
            'width': .5,
            'height': 1,
            'contours': contours,
          },
      ];
      rpc.controller.add({
        'method': 'item/completed',
        'params': {
          'threadId': 'thread-1',
          'item': {
            'type': 'agentMessage',
            'text': jsonEncode({'parts': parts}),
          },
        },
      });
      rpc.controller.add({
        'method': 'turn/completed',
        'params': {
          'threadId': 'thread-1',
          'turn': {'status': 'completed'},
        },
      });
      await tester.pump();
      await request;
      expect(result, parts);
      expect(error, isNull);
      addTearDown(ai.close);
    },
  );

  testWidgets('ordinary planning keeps its four-minute deadline', (
    tester,
  ) async {
    final rpc = FakeRpc()..finish = false;
    final ai = LocalStudioAi(rpc);
    Object? error;
    final request = ai
        .generate(
          instructions: 'Plan',
          prompt: 'Topic',
          schema: {},
          model: 'test',
        )
        .then<void>((_) {}, onError: (Object value) => error = value);
    await tester.pump();
    await tester.pump(const Duration(minutes: 4));
    await request;
    expect(error, isA<TimeoutException>());
    expect(rpc.calls.where((c) => c.$1 == 'turn/interrupt'), hasLength(1));
    addTearDown(ai.close);
  });

  testWidgets(
    'region deadline remains bounded with localized feedback and unchanged approved artwork',
    (tester) async {
      final bytes = (await tester.runAsync(
        () => png(const Color(0xff2874a6)),
      ))!;
      final rpc = FakeRpc()..finish = false;
      final ai = CodexReferenceImageAi(
        FakeRpc(),
        home: Directory.systemTemp,
        segmenter: LocalStudioAi(rpc),
      );
      final repo = MemoryReferenceRepository()
        ..doc = ReferenceDocument(
          reference: base64Encode(bytes),
          boards: [
            ReferenceBoard(
              id: 'board',
              title: 'Approved',
              prompt: 'Topic',
              image: base64Encode(bytes),
              approved: true,
            ),
          ],
        );
      final planner = FakeStudioAi();
      final cubit = ReferenceCubit(
        projectId: 'project',
        repository: repo,
        images: ai,
        planner: planner,
        model: 'test',
      );
      await cubit.load();
      final before = repo.doc!.toJson();
      final request = cubit.suggestRegions('board');
      await tester.pump();
      expect(cubit.state.busy, isTrue);
      expect(cubit.state.message, contains('several minutes'));
      expect(arabicStrings[cubit.state.message], isNotEmpty);
      await tester.pump(const Duration(minutes: 10));
      await request;
      expect(cubit.state.busy, isFalse);
      expect(
        cubit.state.message,
        ReferenceImageFailure(ReferenceImageFailureCode.regionTimeout)
            .userMessage,
      );
      expect(arabicStrings[cubit.state.message], isNotEmpty);
      expect(cubit.state.document.toJson(), before);
      expect(repo.doc!.toJson(), before);
      expect(rpc.calls.where((c) => c.$1 == 'turn/start'), hasLength(1));
      expect(rpc.calls.where((c) => c.$1 == 'turn/interrupt'), hasLength(1));
      rpc.controller.add({
        'method': 'turn/completed',
        'params': {
          'threadId': 'thread-1',
          'turn': {'status': 'completed'},
        },
      });
      await tester.pump();
      expect(repo.doc!.toJson(), before);
      addTearDown(cubit.close);
      addTearDown(planner.close);
    },
  );

  testWidgets('region analysis can be cancelled during the extended window', (
    tester,
  ) async {
    final rpc = FakeRpc()..finish = false;
    final ai = CodexReferenceImageAi(
      FakeRpc(),
      home: Directory.systemTemp,
      segmenter: LocalStudioAi(rpc),
    );
    Object? error;
    final request = ai
        .regions(model: 'test', image: Uint8List.fromList([1, 2, 3]))
        .then<void>((_) {}, onError: (Object value) => error = value);
    await tester.pump();
    await tester.pump(const Duration(minutes: 5));
    await ai.cancel();
    await tester.pump();
    await request;
    expect(
      error,
      isA<CodexFailure>().having((e) => e.code, 'code', 'cancelled'),
    );
    expect(rpc.calls.where((c) => c.$1 == 'turn/start'), hasLength(1));
    addTearDown(ai.close);
  });
}
