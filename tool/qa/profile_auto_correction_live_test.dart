// Explicit real-account regression of the reported Without Pub board. Uses
// isolated in-memory drafts; no user project or account state is modified.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/design_profiles/data/default_design_profile.dart';
import 'package:mbsketch/features/reference_studio/domain/sessions/reference_cubit.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_document.dart';
import 'package:mbsketch/features/script_studio/data/codex_rpc_client.dart';

import '../../test/reference_studio_test.dart' show MemoryReferenceRepository;
import 'profile_fidelity_live_test.dart'
    show ObservedPlanner, ObservedImages, output;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'reported Without Pub board completes automatic generation and review',
    () async {
      final homePath = Platform.environment['PROFILE_QA_HOME'];
      expect(
        homePath,
        isNotNull,
        reason: 'Set the existing app-owned Codex home.',
      );
      final profile = await loadDefaultDesignProfile();
      final fixture = jsonDecode(
        await File('test/fixtures/profile_fidelity/without_pub.json')
            .readAsString(),
      ) as Map;
      final home = Directory(homePath!);
      final ai = ObservedPlanner(CodexRpcClient(home: home))
        ..topic = 'without-pub';
      final images = ObservedImages(
        CodexRpcClient(home: home, imageGeneration: true),
        home: home,
      )..topic = 'without-pub';
      await Directory(output).create(recursive: true);
      final account = await ai.connect();
      expect(account.signedIn, true);
      final board = ReferenceBoard(
        title: fixture['title'],
        prompt: fixture['prompt'],
        sourceScript: fixture['sourceScript'],
        profile: profile,
      );
      final repository = MemoryReferenceRepository()
        ..doc = ReferenceDocument(
          reference: base64Encode(profile.references.first.png),
          profile: profile,
          boards: [board],
        );
      final session = ReferenceCubit(
        projectId: 'without-pub-review',
        repository: repository,
        planner: ai,
        images: images,
        model: account.model,
        ownsImages: false,
      );
      final messages = <String>[];
      final subscription = session.stream.listen((s) {
        if (s.message.isNotEmpty) messages.add(s.message);
      });
      try {
        await session.load();
        await session.generate(board.id, '');
        final result = session.state.document.boards.single;
        await File('$output/result.json').writeAsString(
          jsonEncode({
            'passedIndependentReview': result.candidate != null,
            'message': session.state.message,
            'details': session.state.details,
            'progress': messages,
            'model': account.model,
            'imageRequests': images.call,
            'visionRequests': ai.call,
          }),
        );
        await File('$output/draft.json')
            .writeAsString(session.state.document.encode());
        expect(
          result.candidate,
          isNotNull,
          reason: '${session.state.message}\n${session.state.details}',
        );
        await File('$output/without-pub-accepted.png')
            .writeAsBytes(base64Decode(result.candidate!));
        expect(
          result.approved,
          false,
          reason: 'The user still approves the reviewed candidate.',
        );
      } finally {
        await subscription.cancel();
        await session.close();
        await images.close();
        await ai.close();
      }
    },
    timeout: const Timeout(Duration(minutes: 45)),
  );
}
