// Explicit live-account QA. Run with flutter test and PROFILE_QA_HOME set to
// the existing app-owned Codex home; never reads or writes user projects.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/design_profiles/infrastructure/default_design_profile.dart';
import 'package:mbsketch/features/reference_studio/reference_cubit.dart';
import 'package:mbsketch/features/reference_studio/reference_image_ai_io.dart';
import 'package:mbsketch/features/script_studio/infrastructure/codex_rpc_client.dart';
import 'package:mbsketch/features/script_studio/infrastructure/studio_ai_io.dart';

import '../../test/reference_studio_test.dart' show MemoryReferenceRepository;

final output =
    Platform.environment['PROFILE_QA_OUTPUT'] ??
    'artifacts/qa/profile-fidelity/live';

class ObservedPlanner extends LocalStudioAi {
  ObservedPlanner(super.rpc);
  String topic = '';
  int call = 0;
  @override
  Future<Map<String, dynamic>> generateReferences({
    required String instructions,
    required String prompt,
    required Map<String, dynamic> schema,
    required String model,
    required List<Uint8List> images,
    String effort = '',
  }) async {
    final result = await super.generateReferences(
      instructions: instructions,
      prompt: prompt,
      schema: schema,
      model: model,
      images: images,
      effort: effort,
    );
    await File('$output/$topic-planner-${call++}.json').writeAsString(
      const JsonEncoder.withIndent('  ').convert({
        'instructions': instructions,
        'prompt': jsonDecode(prompt),
        'imageCount': images.length,
        'response': result,
      }),
    );
    return result;
  }
}

class ObservedImages extends CodexReferenceImageAi {
  ObservedImages(super.rpc, {required super.home});
  String topic = '';
  int call = 0;
  @override
  Future<Uint8List> generateReferences({
    required String model,
    required String prompt,
    required List<Uint8List> references,
    Uint8List? target,
  }) async {
    final result = await super.generateReferences(
      model: model,
      prompt: prompt,
      references: references,
      target: target,
    );
    final path = '$output/$topic-attempt-${call++}';
    await File('$path.png').writeAsBytes(result);
    await File('$path.json').writeAsString(
      jsonEncode({
        'prompt': prompt,
        'referenceCount': references.length,
        'hasTarget': target != null,
      }),
    );
    return result;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('three real subjects use shared planning, generation and visual review', () async {
    final homePath = Platform.environment['PROFILE_QA_HOME'];
    expect(
      homePath,
      isNotNull,
      reason: 'Set the existing app-owned Codex home.',
    );
    final home = Directory(homePath!);
    await Directory(output).create(recursive: true);
    final planner = ObservedPlanner(CodexRpcClient(home: home));
    final images = ObservedImages(
      CodexRpcClient(home: home, imageGeneration: true),
      home: home,
    );
    final profile = await loadDefaultDesignProfile();
    final results = <Map<String, dynamic>>[];
    try {
      final connection = await planner.connect();
      expect(connection.signedIn, true);
      for (final (i, ref) in profile.references.indexed) {
        await File('$output/reference-${i + 1}.png').writeAsBytes(ref.png);
      }
      const topics = {
        'code-error':
            'Explain a JavaScript ReferenceError in one scene. '
            'Show an illustrative code editor with exactly: console.log(total); '
            'and a terminal message: ReferenceError: total is not defined. '
            'Explain that total must be declared before use. Show the corrected '
            'example exactly: const total = 3; then console.log(total); and '
            'output 3. Title: Declare before use. Use a composition suited to '
            'the cause and correction with realistic editor details. '
            'Do not reuse reference code, names, filenames or arrangement.',
        'app-interface':
            'Explain finding a saved recipe in a recipe app in '
            'one scene. Title: Find your recipe. Show a detailed plausible '
            'mobile interface with a search field, category chips, recipe '
            'thumbnails, cooking time and a saved bookmark state. Exact labels: '
            'Recipes, Search recipes, Saved, Tomato soup, 20 min. Use a '
            'functional enlarged detail or original composition to explain '
            'how the bookmark marks a saved recipe. No invented nutrition claims. '
            'Keep consistent lettering and care without copying the reference app.',
        'concept-relations':
            'Explain the relationship between a browser, a '
            'server and a database in one scene. Title: Where your request goes. '
            'Show a purposeful request from browser to server, query from server '
            'to database, data returning to the server and response returning '
            'to the browser. Exact labels: Browser, Server, Database, Request, '
            'Query, Data, Response. Show recognizable internal details and '
            'distinguishable directions. Use an original explanatory composition '
            'instead of a recurring grid of colored cards. No unrelated metaphor.',
      };
      for (final entry in topics.entries) {
        planner.topic = images.topic = entry.key;
        final cubit = ReferenceCubit(
          projectId: 'qa-${entry.key}',
          repository: MemoryReferenceRepository(),
          images: images,
          planner: planner,
          model: connection.model,
          initialProfile: profile,
          ownsImages: false,
        );
        try {
          await cubit.load();
          await cubit.plan(entry.value, sceneCount: 1);
          expect(
            cubit.state.document.boards,
            hasLength(1),
            reason: cubit.state.message,
          );
          final board = cubit.state.document.boards.single;
          await cubit.generate(board.id, '');
          final candidate = cubit.state.document.boards.single.candidate;
          if (candidate != null) {
            await File('$output/${entry.key}-accepted.png')
                .writeAsBytes(base64Decode(candidate));
          }
          await File('$output/${entry.key}-draft.json')
              .writeAsString(cubit.state.document.encode());
          results.add({
            'topic': entry.key,
            'candidatePassedReview': candidate != null,
            'message': cubit.state.message,
            'model': connection.model,
          });
          await File(
            '$output/results.json',
          ).writeAsString(const JsonEncoder.withIndent('  ').convert(results));
        } finally {
          await cubit.close();
        }
      }
      expect(
        results.every((r) => r['candidatePassedReview'] == true),
        true,
        reason: jsonEncode(results),
      );
    } finally {
      await images.close();
      await planner.close();
    }
  }, timeout: const Timeout(Duration(minutes: 45)));
}
