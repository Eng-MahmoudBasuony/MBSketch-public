import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_document.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_production.dart';
import 'package:mbsketch/features/technical_studio/domain/composition/technical_board_composer.dart';
import 'package:mbsketch/features/technical_studio/domain/composition/technical_board_production.dart';
import 'package:mbsketch/features/video_director/domain/director_spend.dart';
import 'package:mbsketch/features/video_director/data/director_generation_services_io.dart';
import 'package:mbsketch/features/video_director/data/director_spend_io.dart';

import 'reference_studio_test.dart' show png, FakeVectorizer;
import 'script_studio_rpc_test.dart' show FakeRpc;

/// Synthetic transport only. Production AI/region/image wrappers execute, but
/// no subprocess, real account lookup, network or generation service is used.
class _ReplyRpc extends FakeRpc {
  final answers = <Map<String, dynamic>>[];
  int get turns => calls.where((c) => c.$1 == 'turn/start').length;
  @override
  Future<Map<String, dynamic>> request(
    String method,
    Map<String, dynamic> params,
  ) async {
    if (method == 'modelProvider/capabilities/read') {
      calls.add((method, params));
      return {'imageGeneration': true};
    }
    if (method != 'turn/start') return super.request(method, params);
    calls.add((method, params));
    final answer = answers.removeAt(0);
    scheduleMicrotask(() {
      controller.add({
        'method': 'item/completed',
        'params': {
          'threadId': params['threadId'],
          'item': {'type': 'agentMessage', 'text': jsonEncode(answer)},
        },
      });
      controller.add({
        'method': 'turn/completed',
        'params': {
          'threadId': params['threadId'],
          'turn': {'status': 'completed'},
        },
      });
    });
    return {
      'turn': {'id': 'synthetic-turn'},
    };
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('real director composition blocks images and all three fake clients after classification proves 22 > 20, including reopen', () async {
    final root = await Directory.systemTemp.createTemp(
      'director-composition-budget-',
    );
    final art = ArtworkStore();
    final planner = _ReplyRpc()
      ..answers.addAll([
        {'ok': true},
        {
          'visual': {'kind': 'illustration'},
        },
      ]);
    final segmenter = _ReplyRpc(), image = _ReplyRpc();
    final services = composeDirectorGenerationServices(
      repository: FileDirectorSpendRepository(root),
      home: root,
      projectId: 'same-project',
      plannerRpc: planner,
      segmenterRpc: segmenter,
      imageRpc: image,
    );
    try {
      final connection = await services.planner.connect();
      await services.spending.prepare(
        input: {'source': 'same input'},
        model: connection.model,
      );
      await services.planner.generate(
        model: connection.model,
        instructions: 'Synthetic paid planning',
        prompt: '{}',
        schema: {
          'type': 'object',
          'properties': {
            'ok': {'type': 'boolean'},
          },
        },
      );
      await services.spending.plan(['main', 'manual', 'direct', 'graph'], 9);
      final production = ReferenceProduction(
        planner: services.planner,
        images: services.images,
        vectorizer: FakeVectorizer(),
        technical: TechnicalBoardProduction(
          services.planner,
          TechnicalBoardComposer(art),
        ),
      );
      final bytes = await png(const Color(0xffffffff));
      await expectLater(
        production.produce(
          model: connection.model,
          script: 'Complete source',
          direction: '',
          reference: bytes,
          canvas: const Size(960, 540),
          active: () => true,
          progress: (_) {},
          validateNarration: (_) {},
          plannedBoards: [
            for (final id in ['main', 'manual', 'direct', 'graph'])
              ReferenceBoard(
                id: id,
                title: id,
                prompt: 'Actual unit test',
                narration: 'Complete source',
              ),
          ],
          onClassified: services.spending.classified,
        ),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'budget',
            directorSpendTooSmall,
          ),
        ),
      );
      expect(planner.turns, 2);
      expect(image.turns, 0);
      expect(segmenter.turns, 0);
      // A swallowed upper-layer error cannot reopen the spending path.
      await expectLater(
        services.images.regions(model: connection.model, image: bytes),
        throwsFormatException,
      );
      await expectLater(
        services.images.generate(
          model: connection.model,
          prompt: 'Synthetic only',
          reference: bytes,
        ),
        throwsFormatException,
      );
      expect(image.turns, 0);
      expect(segmenter.turns, 0);
      await services.spending.prepare(
        input: {'source': 'same input'},
        model: connection.model,
      );
      await expectLater(
        services.planner.generate(
          model: connection.model,
          instructions: '',
          prompt: '',
          schema: {},
        ),
        throwsFormatException,
      );
      expect(planner.turns, 2);
      expect(
        services.spending.snapshot.record!.used(DirectorSpendKind.text),
        2,
      );
    } finally {
      await services.images.close();
      await services.planner.close();
      await services.spending.close();
      await art.dispose();
      await root.delete(recursive: true);
    }
  });
  test('unsupported account retains ordinary signed-out connect behavior without dispatch', () async {
    final root = await Directory.systemTemp.createTemp('director-signed-out-');
    final a = _ReplyRpc()..signedIn = false, b = _ReplyRpc(), c = _ReplyRpc();
    final services = composeDirectorGenerationServices(
      repository: FileDirectorSpendRepository(root),
      home: root,
      projectId: 'project',
      plannerRpc: a,
      segmenterRpc: b,
      imageRpc: c,
    );
    try {
      expect((await services.planner.connect()).signedIn, false);
      expect(a.turns, 0);
    } finally {
      await services.images.close();
      await services.planner.close();
      await services.spending.close();
      await root.delete(recursive: true);
    }
  });
}
