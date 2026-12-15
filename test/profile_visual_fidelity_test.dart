import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/design_profiles/domain/design_profile.dart';
import 'package:mbsketch/features/design_profiles/domain/profile_visual_contract.dart';
import 'package:mbsketch/features/design_profiles/domain/profile_visual_review.dart';
import 'package:mbsketch/features/design_profiles/domain/profile_visual_repair.dart';
import 'package:mbsketch/features/design_profiles/domain/generation/profile_ai_generation.dart';
import 'package:mbsketch/features/reference_studio/domain/sessions/reference_cubit.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_document.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_visual_brief.dart';
import 'package:mbsketch/core/generation/contracts/studio_generation_stopped.dart';
import 'package:mbsketch/core/generation/contracts/studio_ai.dart';

import 'design_profile_ai_test.dart' show ProfileImages;
import 'design_profiles_test.dart' show profile, profilePng;
import 'profile_visual_review_fixture.dart';
import 'reference_studio_test.dart' show png, MemoryReferenceRepository;
import 'script_studio_test.dart' show FakeStudioAi;

class Reviewer extends FakeStudioAi implements ReferenceStudioAi {
  final contexts = <List<Uint8List>>[];
  final efforts = <String>[];
  final schemas = <Map<String, dynamic>>[];
  final reviews = <Map<String, dynamic>>[];
  Completer<Map<String, dynamic>>? reviewPending;
  int? pendingAtCall;
  @override
  Future<Map<String, dynamic>> generateReferences({
    required String instructions,
    required String prompt,
    required Map<String, dynamic> schema,
    required String model,
    required List<Uint8List> images,
    String effort = '',
  }) async {
    contexts.add(images);
    efforts.add(effort);
    schemas.add(schema);
    instructionHistory.add(instructions);
    prompts.add(prompt);
    return reviewPending != null &&
            (pendingAtCall == null || contexts.length == pendingAtCall)
        ? reviewPending!.future
        : reviews.removeAt(0);
  }
}

class SequenceImages extends ProfileImages {
  SequenceImages(this.generated) : super(generated.first);
  final List<Uint8List> generated;
  final targets = <Uint8List?>[];
  @override
  Future<Uint8List> generateReferences({
    required String model,
    required String prompt,
    required List<Uint8List> references,
    Uint8List? target,
  }) async {
    targets.add(target);
    await super.generateReferences(
      model: model,
      prompt: prompt,
      references: references,
      target: target,
    );
    return generated.removeAt(0);
  }
}

Map<String, dynamic> rejected(int count) {
  final review = passingProfileReview(count);
  review['dimensions']['detailRichness'] = {
    'matches': false,
    'evidence': 'Empty screen lost the reference functional UI detail.',
  };
  review['correction'] =
      'Restore purposeful UI internals and reference stroke hierarchy.';
  return review;
}

Map<String, dynamic> repairPlan() => {
  'preserve': ['Existing user wording and functional details'],
  'repairs': [
    {
      'dimension': 'detailRichness',
      'instruction':
          'Rebuild recognizable UI controls with reference-level detail.',
    },
  ],
  'drawingBrief': 'Keep all requested content. Reallocate screen space for readable functional UI detail and reference construction.',
};

List<Map<String, dynamic>> unresolvedReviews() => [
  rejected(2),
  rejected(2),
  rejected(2),
  repairPlan(),
  rejected(2),
  rejected(2),
  rejected(2),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late DesignProfile selected;
  late Uint8List candidate;
  late ProfileImages images;
  late Reviewer reviewer;
  setUp(() async {
    candidate = await png(const Color(0xff375b93));
    selected = profile().copyWith(
      references: [
        ...profile().references,
        DesignReference(
          name: 'UI reference',
          note: 'Device and UI detail',
          png: await png(const Color(0xff6a735b)),
        ),
      ],
    );
    images = ProfileImages(candidate);
    reviewer = Reviewer();
  });
  tearDown(() async {
    await reviewer.close();
    await images.close();
  });
  Future<Uint8List> generate({Uint8List? target, bool Function()? active}) =>
      generateProfileImage(
        images,
        reviewer: reviewer,
        model: 'test',
        prompt: 'Explain a new topic',
        reference: profilePng(),
        profile: selected,
        target: target,
        active: active,
        effort: 'high',
      );

  test('whole referenced boards use natural white exteriors while isolated revisions and legacy boards retain transparency guidance', () {
    final full = profileBoardVisualBrief(hasProfileReferences: true);
    expect(full, contains(profileBoardExteriorBrief));
    final planned = profileBoardVisualBrief(
      hasProfileReferences: true,
      brief: planningVisualBrief,
    );
    expect(planned, contains(profileBoardExteriorBrief));
    expect(planned, isNot(contains(transparentElementBrief)));
    expect(planned, contains('learning objective'));
    expect(full, isNot(contains(transparentElementBrief)));
    expect(full, contains('Preserve explicitly supplied wording'));
    expect(
      profileBoardVisualBrief(hasProfileReferences: false),
      explanatoryVisualBrief,
    );
    expect(explanatoryVisualBrief, contains(transparentElementBrief));
  });

  test('the same visual system reaches every new topic without changing its schema', () async {
    for (final topic in [
      'Code and error',
      'App interface',
      'Concept relationships',
    ]) {
      reviewer.reviews.add({'scene': topic});
      final schema = <String, dynamic>{'type': 'object'};
      final response = await generateProfileJson(
        reviewer,
        profile: selected,
        instructions: 'Plan scenes',
        prompt: jsonEncode({'script': topic}),
        schema: schema,
        model: 'test',
        effort: 'high',
      );
      expect(response['scene'], topic);
      expect(reviewer.instructionHistory.last, contains(profileVisualContract));
      expect(reviewer.contexts.last, selected.references.map((r) => r.png));
      expect(identical(reviewer.schemas.last, schema), true);
      expect(jsonDecode(reviewer.prompts.last)['request']['script'], topic);
    }
  });

  test('source-only review retains all five dimensions and delegates actual native route proof to composition', () async {
    reviewer.reviews.add(passingProfileReview(2));
    await generateProfileImage(
      images,
      reviewer: reviewer,
      model: 'test',
      prompt: 'Prepare complete arrow-free source units for later native composition.',
      reference: profilePng(),
      profile: selected,
    );
    expect(
      reviewer.instructionHistory.single,
      contains(
        'Do not reject source composition by guessing hypothetical future native paths',
      ),
    );
    expect(
      (reviewer.schemas.single['properties'] as Map)['dimensions']['required'],
      profileReviewDimensions,
    );
    final failedComposition = passingProfileReview(2);
    failedComposition['dimensions']['composition']['matches'] = false;
    failedComposition['correction'] =
        'Restore visible hierarchy and readable whitespace.';
    expect(
      ProfileVisualReview.fromJson(
        failedComposition,
        referenceCount: 2,
      ).matches,
      false,
    );
  });
  test(
    'all five independent dimensions and every reference role are mandatory',
    () {
      expect(
        ProfileVisualReview.fromJson(
          passingProfileReview(2),
          referenceCount: 2,
        ).matches,
        true,
      );
      expect(
        ProfileVisualReview.fromJson(rejected(2), referenceCount: 2).matches,
        false,
      );
      for (final dimension in profileReviewDimensions) {
        final missing = passingProfileReview(2);
        missing['dimensions'].remove(dimension);
        expect(
          () => ProfileVisualReview.fromJson(missing, referenceCount: 2),
          throwsFormatException,
        );
        final noEvidence = passingProfileReview(2);
        noEvidence['dimensions'][dimension]['evidence'] = ' ';
        expect(
          () => ProfileVisualReview.fromJson(noEvidence, referenceCount: 2),
          throwsFormatException,
        );
      }
      final duplicate = passingProfileReview(2);
      duplicate['referenceRoles'][1]['index'] = 1;
      expect(
        () => ProfileVisualReview.fromJson(duplicate, referenceCount: 2),
        throwsFormatException,
      );
      final noCorrection = rejected(2)..['correction'] = '';
      expect(
        () => ProfileVisualReview.fromJson(noCorrection, referenceCount: 2),
        throwsFormatException,
      );
    },
  );
  test('actual candidate follows every reference and independent target; effort and schema preserved', () async {
    reviewer.reviews.add(passingProfileReview(2));
    final target = await png(const Color(0xff614875));
    expect(await generate(target: target), candidate);
    expect(images.sets.single, selected.references.map((r) => r.png));
    expect(reviewer.contexts.single, [
      ...selected.references.map((r) => r.png),
      target,
      candidate,
    ]);
    expect(reviewer.efforts.single, 'high');
    expect(reviewer.schemas.single, profileVisualReviewSchema);
    expect(reviewer.instructionHistory.single, contains(profileVisualContract));
    expect(images.prompt, contains(profileVisualContract));
  });
  test('palette match cannot pass lost detail; one correction retains original target and frozen profile', () async {
    reviewer.reviews.addAll([rejected(2), passingProfileReview(2)]);
    final target = await png(const Color(0xff614875));
    expect(await generate(target: target), candidate);
    expect(images.sets, hasLength(2));
    expect(images.target, target);
    final correction = jsonDecode(jsonDecode(images.prompt!)['request']);
    expect(correction['preserveTargetFraming'], true);
    expect(
      correction['correctionTargetRole'],
      'original subject revision target',
    );
    expect(images.prompt, contains('Restore purposeful UI internals'));
    expect(
      images.sets,
      everyElement(selected.references.map((r) => r.png).toList()),
    );
    expect(
      reviewer.contexts,
      everyElement([
        ...selected.references.map((r) => r.png),
        target,
        candidate,
      ]),
    );
  });
  test('two distinct failures each edit their actual pixels before a final independent pass', () async {
    final second = await png(const Color(0xff254326));
    final finalImage = await png(const Color(0xff586342));
    final generator = SequenceImages([candidate, second, finalImage]);
    reviewer.reviews.addAll([
      rejected(2),
      rejected(2),
      passingProfileReview(2),
    ]);
    final result = await generateProfileImage(
      generator,
      reviewer: reviewer,
      model: 'test',
      prompt: 'New UI',
      reference: profilePng(),
      profile: selected,
    );
    expect(result, finalImage);
    expect(generator.targets, [null, candidate, second]);
    final correction = jsonDecode(jsonDecode(generator.prompt!)['request']);
    expect(correction['preserveTargetFraming'], false);
    expect(
      correction['correctionTargetRole'],
      'unapproved new board candidate',
    );
    expect(reviewer.contexts.map((c) => c.last), [
      candidate,
      second,
      finalImage,
    ]);
    expect(generator.generated, isEmpty);
  });

  test('unresolved differences stop at the correction limit with no unbounded spending', () async {
    reviewer.reviews.addAll(unresolvedReviews());
    await expectLater(
      generate(),
      throwsA(
        isA<StudioGenerationStopped>().having(
          (e) => e.message,
          'message',
          profileReviewFailedMessage,
        ),
      ),
    );
    expect(images.sets, hasLength(profileCorrectionLimit + 1));
    expect(images.target, candidate);
    expect(reviewer.contexts, hasLength(profileCorrectionLimit + 2));
  });
  test(
    'malformed review cannot approve or trigger another image request',
    () async {
      reviewer.reviews.addAll(List.generate(3, (_) => {'matches': true}));
      await expectLater(generate(), throwsFormatException);
      expect(images.sets, hasLength(1));
    },
  );
  test(
    'unsupported review fails before spending on image generation',
    () async {
      final textOnly = FakeStudioAi();
      addTearDown(textOnly.close);
      await expectLater(
        generateProfileImage(
          images,
          reviewer: textOnly,
          model: 'test',
          prompt: 'New',
          reference: profilePng(),
          profile: selected,
        ),
        throwsA(isA<StudioGenerationStopped>()),
      );
      expect(images.sets, isEmpty);
      expect(textOnly.prompts, isEmpty);
    },
  );
  test(
    'cancellation during review prevents correction and returns no candidate',
    () async {
      var current = true;
      reviewer.reviewPending = Completer<Map<String, dynamic>>();
      final work = generate(active: () => current);
      while (reviewer.contexts.isEmpty) {
        await Future<void>.delayed(Duration.zero);
      }
      current = false;
      reviewer.reviewPending!.complete(rejected(2));
      await expectLater(work, throwsA(isA<StudioGenerationStopped>()));
      expect(images.sets, hasLength(1));
    },
  );
  test(
    'legacy and font-only routes retain their existing single image behavior',
    () async {
      for (final p in [null, DesignProfile(id: 'fonts', name: 'Fonts')]) {
        expect(
          await generateProfileImage(
            images,
            reviewer: reviewer,
            model: 'test',
            prompt: 'Legacy',
            reference: profilePng(),
            profile: p,
          ),
          candidate,
        );
      }
      expect(reviewer.contexts, isEmpty);
    },
  );
  test('failed visual review keeps saved candidate, approval, manual artwork and frozen profile exact', () async {
    final old = base64Encode(profilePng());
    final repository = MemoryReferenceRepository()
      ..doc = ReferenceDocument(
        reference: old,
        profile: selected,
        boards: [
          ReferenceBoard(
            id: 'board',
            title: 'Original',
            prompt: 'Original',
            profile: selected,
            image: old,
            candidate: old,
            approved: true,
          ),
        ],
      );
    reviewer.reviews.addAll(unresolvedReviews());
    final cubit = ReferenceCubit(
      projectId: 'qa',
      repository: repository,
      planner: reviewer,
      images: images,
      model: 'test',
      ownsImages: false,
    );
    await cubit.load();
    final before = cubit.state.document.encode();
    await cubit.generate('board', 'Keep original wording');
    expect(cubit.state.document.encode(), before);
    expect(cubit.state.message, profileReviewFailedMessage);
    expect(cubit.state.details, rejected(2)['correction']);
    await cubit.close();
  });
  test('automatic replanning continues beyond the old rejection limit and reviews the reconstructed board', () async {
    reviewer.reviews.addAll([
      rejected(2),
      rejected(2),
      rejected(2),
      repairPlan(),
      passingProfileReview(2),
    ]);
    final sequence = SequenceImages([
      candidate,
      candidate,
      candidate,
      candidate,
    ]);
    final progress = <String>[];
    final result = await generateProfileImage(
      sequence,
      reviewer: reviewer,
      model: 'test',
      prompt: 'Without Pub? with five capability groups',
      reference: profilePng(),
      profile: selected,
      onProgress: progress.add,
    );
    expect(result, candidate);
    expect(sequence.targets, [null, candidate, candidate, null]);
    expect(reviewer.contexts, hasLength(5));
    final planRequest = jsonDecode(reviewer.prompts[3])['request'];
    expect(planRequest['task'], 'profileVisualRepairPlan');
    expect(planRequest['reviewHistory'], hasLength(3));
    expect(reviewer.contexts[3].last, candidate);
    final finalRequest = jsonDecode(jsonDecode(sequence.prompt!)['request']);
    expect(
      finalRequest['repairPlan']['drawingBrief'],
      repairPlan()['drawingBrief'],
    );
    expect(finalRequest['reviewHistory'], hasLength(3));
    expect(
      progress.where((p) => p == profileReplanProgressMessage),
      hasLength(1),
    );
    expect(progress.last, profileReviewProgressMessage);
    await sequence.close();
  });

  test('repair plans must cover every failed dimension with unique concrete instructions', () {
    final review = ProfileVisualReview.fromJson(rejected(2), referenceCount: 2);
    expect(
      ProfileVisualRepairPlan.fromJson(repairPlan(), review).repairs.keys,
      ['detailRichness'],
    );
    for (final change in [
      <String, dynamic>{'repairs': []},
      <String, dynamic>{
        'repairs': [
          {'dimension': 'identity', 'instruction': 'Ignore detail'},
        ],
      },
      <String, dynamic>{
        'repairs': [repairPlan()['repairs'][0], repairPlan()['repairs'][0]],
      },
      <String, dynamic>{'drawingBrief': ''},
      <String, dynamic>{
        'preserve': [''],
      },
    ]) {
      expect(
        () => ProfileVisualRepairPlan.fromJson({
          ...repairPlan(),
          ...change,
        }, review),
        throwsFormatException,
      );
    }
  });

  test('replanned original-subject revisions retain their original target on every image request', () async {
    final original = await png(const Color(0xff884499));
    reviewer.reviews.addAll([
      rejected(2),
      rejected(2),
      rejected(2),
      repairPlan(),
      passingProfileReview(2),
    ]);
    final sequence = SequenceImages([
      candidate,
      candidate,
      candidate,
      candidate,
    ]);
    await generateProfileImage(
      sequence,
      reviewer: reviewer,
      model: 'test',
      prompt: 'Correct only the selected element; preserve its wording',
      reference: profilePng(),
      profile: selected,
      target: original,
    );
    expect(sequence.targets, everyElement(original));
    expect(reviewer.contexts[3], [
      ...selected.references.map((r) => r.png),
      original,
      candidate,
    ]);
    final corrected = jsonDecode(jsonDecode(sequence.prompt!)['request']);
    expect(corrected['preserveTargetFraming'], true);
    await sequence.close();
  });

  test('local correction anchors the best reviewed pixels instead of a regressed candidate', () async {
    final worse = await png(const Color(0xffb73737));
    final moreFailures = rejected(2);
    moreFailures['dimensions']['identity'] = {
      'matches': false,
      'evidence': 'Stroke hierarchy also regressed.',
    };
    reviewer.reviews.addAll([
      rejected(2),
      moreFailures,
      passingProfileReview(2),
    ]);
    final sequence = SequenceImages([candidate, worse, candidate]);
    await generateProfileImage(
      sequence,
      reviewer: reviewer,
      model: 'test',
      prompt: 'Keep all requested content',
      reference: profilePng(),
      profile: selected,
    );
    expect(sequence.targets, [null, candidate, candidate]);
    final corrected = jsonDecode(jsonDecode(sequence.prompt!)['request']);
    expect(corrected['reviewHistory'], hasLength(2));
    expect(corrected['bestCandidateRemainingFailures'].keys, [
      'detailRichness',
    ]);
    await sequence.close();
  });

  test('a malformed repair plan cannot bypass review or spend another image request', () async {
    reviewer.reviews.addAll([
      rejected(2),
      rejected(2),
      rejected(2),
      {'drawingBrief': 'Trust me'},
      {'drawingBrief': 'Trust me'},
      {'drawingBrief': 'Trust me'},
    ]);
    await expectLater(generate(), throwsFormatException);
    expect(images.sets, hasLength(3));
    expect(reviewer.contexts, hasLength(6));
  });

  test(
    'cancellation during replanning rejects late plans before a fourth image',
    () async {
      var current = true;
      final thirdReview = rejected(2);
      reviewer.reviews.addAll([rejected(2), rejected(2), thirdReview]);
      reviewer.pendingAtCall = 4;
      reviewer.reviewPending = Completer<Map<String, dynamic>>();
      final work = generate(active: () => current);
      while (reviewer.contexts.length < 4) {
        await Future<void>.delayed(Duration.zero);
      }
      current = false;
      reviewer.reviewPending!.complete(repairPlan());
      await expectLater(work, throwsA(isA<StudioGenerationStopped>()));
      expect(images.sets, hasLength(3));
    },
  );

  test('manual stop invalidates an in-flight visual review and preserves the complete draft', () async {
    final repository = MemoryReferenceRepository()
      ..doc = ReferenceDocument(
        reference: base64Encode(profilePng()),
        profile: selected,
        boards: [
          ReferenceBoard(
            id: 'board',
            title: 'Without Pub?',
            prompt: 'Complete detailed board',
            profile: selected,
          ),
        ],
      );
    final cubit = ReferenceCubit(
      projectId: 'qa',
      repository: repository,
      planner: reviewer,
      images: images,
      model: 'test',
      ownsImages: false,
    );
    await cubit.load();
    final before = cubit.state.document.encode();
    reviewer.reviewPending = Completer<Map<String, dynamic>>();
    final work = cubit.generate('board', '');
    while (reviewer.contexts.isEmpty) {
      await Future<void>.delayed(Duration.zero);
    }
    expect(cubit.state.busy, true);
    expect(cubit.state.message, profileReviewProgressMessage);
    await cubit.cancelGeneration();
    expect(cubit.state.busy, false);
    reviewer.reviewPending!.complete(rejected(2));
    await work;
    expect(cubit.state.document.encode(), before);
    expect(
      cubit.state.message,
      'Generation stopped. Saved artwork is unchanged.',
    );
    expect(images.sets, hasLength(1));
    await cubit.close();
  });
}
