import 'design_profiles_test.dart' show profilePng;

import 'package:mbsketch/features/design_profiles/domain/design_profile.dart';

import 'profile_visual_review_fixture.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/reference_studio/application/ports/reference_animation_preparer.dart';
import 'package:mbsketch/features/reference_studio/application/animation/reference_animation_production.dart';
import 'package:mbsketch/features/reference_studio/domain/animation/reference_animation_checkpoint.dart';
import 'package:mbsketch/features/reference_studio/application/reference_cubit.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_document.dart';
import 'package:mbsketch/core/generation/contracts/reference_image_ai.dart';
import 'package:mbsketch/features/reference_studio/application/ports/reference_vectorizer.dart';
import 'package:mbsketch/core/generation/contracts/studio_ai.dart';

import 'script_studio_test.dart' show FakeStudioAi;

class AnimationRepository implements ReferenceRepository {
  final docs = <String, ReferenceDocument>{};
  @override
  Future<ReferenceDocument?> read(String id) async => docs[id];
  @override
  Future<void> write(String id, ReferenceDocument doc) async {
    docs[id] = ReferenceDocument.fromJson(doc.toJson());
  }
}

class AnimationImages implements ReferenceImageAi, ReferenceRegionRevisionAi {
  AnimationImages(this.pixels);
  final Uint8List pixels;
  int generations = 0, separations = 0, revisions = 0, closes = 0;
  bool fail = false;
  @override
  Future<bool> available() async => true;
  @override
  Future<void> cancel() async {}
  @override
  Future<void> close() async {
    closes++;
  }

  @override
  Future<Uint8List> generate({
    required String model,
    required String prompt,
    required Uint8List reference,
    Uint8List? target,
  }) async {
    generations++;
    return pixels;
  }

  @override
  Future<List<Map<String, dynamic>>> regions({
    required String model,
    required Uint8List image,
  }) async {
    separations++;
    if (fail) throw StateError('offline');
    return [
      for (final (name, x) in [('App', 0.0), ('Package', .75)])
        {'name': name, 'x': x, 'y': 0.0, 'width': .25, 'height': 1.0},
    ];
  }

  @override
  Future<List<Map<String, dynamic>>> reviseRegions({
    required String model,
    required Uint8List image,
    required String narration,
    required List<String> issues,
    required List<Map<String, dynamic>> previousRegions,
  }) async {
    revisions++;
    return regions(model: model, image: image);
  }
}

class AnimationTracer implements ReferenceVectorizer {
  int calls = 0;
  @override
  Future<String> trace(Uint8List png) async {
    calls++;
    return '<svg xmlns="http://www.w3.org/2000/svg" width="4" height="8"><path d="M0 0H4V8H0Z" fill="black"/></svg>';
  }
}

class AnimationAi extends FakeStudioAi
    implements VisualStudioAi, ReferenceStudioAi {
  final profileWidths = <int>[];
  final profileImages = <int>[];
  final profileDirections = <String>[];
  bool rejectProfileOnce = false, contradictProfileReview = false;
  @override
  Future<Map<String, dynamic>> generateReferences({
    required String instructions,
    required String prompt,
    required Map<String, dynamic> schema,
    required String model,
    required List<Uint8List> images,
    String effort = '',
  }) async {
    final payload = jsonDecode(prompt) as Map;
    profileImages.add(images.length);
    profileWidths.add(ByteData.sublistView(images.last).getUint32(16));
    profileDirections.add(payload['drawingDirection']);
    final result = await generateVisual(
      instructions: instructions,
      prompt: jsonEncode(payload['request']),
      schema: schema,
      model: model,
      image: images.last,
    );
    if ((schema['properties'] as Map).containsKey('profileReview')) {
      final review = passingProfileReview(
        (payload['styleReferencesInOrder'] as List).length,
      );
      if (rejectProfileOnce || contradictProfileReview) {
        rejectProfileOnce = false;
        (review['dimensions'] as Map)['identity']['matches'] = false;
        review['correction'] = 'Follow the profile connector colour.';
        if (!contradictProfileReview) result['approved'] = false;
        result['repairScope'] = 'relationships';
        result['issues'] = [review['correction']];
      }
      result['profileReview'] = review;
    }
    return result;
  }

  int reviews = 0, relations = 0, finalReviews = 0;
  bool failRelations = false, failFinal = false, rejectSource = false;
  int rejectRelationships = 0;
  Completer<Map<String, dynamic>>? pendingRelation;
  @override
  Future<Map<String, dynamic>> generateVisual({
    required String instructions,
    required String prompt,
    required Map<String, dynamic> schema,
    required String model,
    required Uint8List image,
  }) async {
    final supplied = jsonDecode(prompt) as Map;
    if (supplied.containsKey('parts')) {
      reviews++;
      final ids = [for (final p in supplied['parts']) p['id']];
      return {
        'approved': !rejectSource,
        'reviewedPartIds': ids,
        'issues': rejectSource ? ['Remove baked arrows.'] : [],
        'repairScope': rejectSource ? 'source' : 'none',
      };
    }
    if (supplied.containsKey('units')) {
      relations++;
      if (failRelations) throw StateError('offline');
      if (pendingRelation != null) return pendingRelation!.future;
      final units = supplied['units'] as List;
      return {
        'links': [
          {
            'from': units[0]['id'],
            'to': units[1]['id'],
            'name': 'Uses package',
            'evidence': 'App uses Package.',
            'stroke': '#18a1a1',
            'via': [],
          },
        ],
      };
    }
    finalReviews++;
    if (failFinal) throw StateError('offline');
    final ids = [for (final e in supplied['elements']) e['id']];
    final reject = finalReviews <= rejectRelationships;
    return {
      'approved': !reject,
      'repairScope': reject ? 'relationships' : 'none',
      'reviewedGraphicIds': ids,
      'issues': reject ? ['Correct the native relationship direction.'] : [],
      'content': {'claims': [], 'noClaimGraphicIds': ids},
    };
  }
}

Future<Uint8List> sourceImage() async {
  final recorder = PictureRecorder();
  final canvas = Canvas(recorder),
      paint = Paint()
        ..color = const Color(0xff000000)
        ..isAntiAlias = false;
  canvas.drawRect(const Rect.fromLTWH(0, 0, 4, 8), paint);
  canvas.drawRect(const Rect.fromLTWH(12, 0, 4, 8), paint);
  final picture = recorder.endRecording(), image = await picture.toImage(16, 8);
  try {
    return (await image.toByteData(format: ImageByteFormat.png))!.buffer
        .asUint8List();
  } finally {
    image.dispose();
    picture.dispose();
  }
}

class PreparedProbe implements ReferenceAnimationPreparer {
  int calls = 0;
  @override
  Future<Scene> prepare({
    required String projectId,
    required ReferenceBoard board,
    required String reference,
    required Size canvas,
    required String model,
    required bool Function() active,
    void Function(ReferenceAnimationStep)? progress,
  }) async {
    expect(active(), true);
    calls++;
    return Scene(
      id: 'independent',
      graphics: [
        Graphic(id: 'object'),
        Graphic(
          id: 'arrow',
          sourceJson: const {
            'FlutterConnection': {'from': 'object', 'to': 'other'},
          },
        ),
      ],
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AnimationRepository repository;
  late AnimationImages images;
  late AnimationTracer tracer;
  late AnimationAi ai;
  late ArtworkStore art;
  late ReferenceBoard board;
  setUp(() async {
    repository = AnimationRepository();
    images = AnimationImages(await sourceImage());
    tracer = AnimationTracer();
    ai = AnimationAi();
    art = ArtworkStore();
    board = ReferenceBoard(
      id: 'source',
      title: 'Relation',
      prompt: 'App uses Package.',
      sourceScript: 'App uses Package.',
      approved: true,
      independentAnimation: true,
      image: base64Encode(images.pixels),
    );
  });
  tearDown(() async {
    await art.dispose();
  });
  Future<Scene> prepare({
    bool Function()? active,
    Size canvas = const Size(960, 540),
  }) =>
      ReferenceAnimationProduction(
        repository: repository,
        images: images,
        planner: ai,
        vectorizer: tracer,
        artworks: art,
      ).prepare(
        projectId: 'owner',
        board: board,
        reference: board.image!,
        canvas: canvas,
        model: 'm',
        active: active ?? () => true,
      );
  test('manual production composes ordinary independent arrows without narration and caches exact validated result', () async {
    final original = jsonEncode(board.toJson());
    final result = await prepare();
    expect(result.graphics.length, 3);
    expect(result.graphics.last.sourceJson['FlutterConnection'], isA<Map>());
    final arrowId = result.graphics.last.id;
    final traces = tracer.calls;
    final reopened = await prepare();
    expect(reopened.graphics.last.id, arrowId);
    expect(jsonEncode(reopened.toJson()), jsonEncode(result.toJson()));
    expect(images.generations, 0);
    expect(images.separations, 1);
    expect(ai.reviews, 1);
    expect(ai.relations, 1);
    expect(ai.finalReviews, 1);
    expect(tracer.calls, traces);
    expect(images.closes, 0);
    expect(jsonEncode(board.toJson()), original);
  });
  test('failed relationship inference resumes completed separation/review/traces after cold controller recreation', () async {
    ai.failRelations = true;
    await expectLater(prepare(), throwsStateError);
    final traces = tracer.calls;
    expect(repository.docs.values.single.animationPreparation!.reviewed, true);
    ai.failRelations = false;
    final result = await prepare();
    expect(result.graphics.length, 3);
    expect(images.separations, 1);
    expect(ai.reviews, 1);
    expect(tracer.calls, traces);
    expect(images.generations, 0);
  });
  test('final review failure retains connected scene IDs and never repeats relationship inference', () async {
    ai.failFinal = true;
    await expectLater(prepare(), throwsStateError);
    final pending =
        repository.docs.values.single.animationPreparation!.pendingScene!;
    expect(repository.docs.values.single.animationPreparation!.scene, isNull);
    ai.failFinal = false;
    final result = await prepare();
    expect(result.graphics.map((g) => g.id), pending.graphics.map((g) => g.id));
    expect(ai.relations, 1);
    expect(ai.finalReviews, 2);
  });
  test('cancellation during relation inference rejects late result without final checkpoint', () async {
    ai.pendingRelation = Completer();
    var current = true;
    final future = prepare(active: () => current);
    while (ai.relations == 0) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    current = false;
    ai.pendingRelation!.complete({'links': []});
    await expectLater(future, throwsFormatException);
    expect(repository.docs.values.single.animationPreparation!.scene, isNull);
    expect(ai.finalReviews, 0);
  });
  test('exhausted saved source-repair budget cannot trigger fresh generation or modify approved source', () async {
    final result = await prepare();
    expect(result.graphics.length, 3);
    final key = repository.docs.keys.single;
    repository.docs[key] = ReferenceDocument(
      reference: board.image,
      boards: [board],
      animationPreparation: const ReferenceAnimationCheckpoint(
        sourceRepairs: referenceAnimationRepairLimit,
      ),
    );
    ai.rejectSource = true;
    await expectLater(
      prepare(),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          referenceAnimationPreparationFailed,
        ),
      ),
    );
    expect(images.generations, 0);
    expect(board.approved, true);
  });
  test('native relationship correction preserves source pixels and traces without image generation', () async {
    ai.rejectRelationships = 1;
    final result = await prepare();
    expect(result.graphics.length, 3);
    expect(ai.relations, 2);
    expect(ai.finalReviews, 2);
    expect(images.generations, 0);
    expect(images.separations, 1);
    expect(
      repository.docs.values.single.animationPreparation!.relationshipRepairs,
      1,
    );
    expect(repository.docs.values.single.boards.single.image, board.image);
  });
  test('source corrections are bounded across attempts and retain approved original', () async {
    ai.rejectSource = true;
    final original = jsonEncode(board.toJson());
    await expectLater(
      prepare(),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          referenceAnimationPreparationFailed,
        ),
      ),
    );
    expect(images.generations, referenceAnimationRepairLimit);
    expect(
      repository.docs.values
          .map((d) => d.animationPreparation!.sourceRepairs)
          .reduce((a, b) => a > b ? a : b),
      referenceAnimationRepairLimit,
    );
    expect(jsonEncode(board.toJson()), original);
    expect(
      repository.docs.keys
          .where((k) => RegExp(r':source:[0-9]+$').hasMatch(k))
          .length,
      referenceAnimationRepairLimit,
    );
  });
  test('native relationship inference and final review retain all profile references and correct connector identity without source regeneration', () async {
    board = ReferenceBoard.fromJson({
      ...board.toJson(),
      'designProfile': DesignProfile(
        id: 'reference-profile',
        name: 'Style',
        direction: 'Use warm amber annotation arrows.',
        references: [
          DesignReference(name: 'Identity', png: images.pixels),
          DesignReference(name: 'Details', png: profilePng()),
        ],
      ).toJson(),
    });
    ai.rejectProfileOnce = true;
    final result = await prepare();
    expect(result.graphics.length, 3);
    expect(images.generations, 0);
    expect(ai.relations, 2);
    expect(ai.finalReviews, 2);
    expect(ai.profileImages, [3, 3, 3, 3]);
    expect(ai.profileWidths, [16, 960, 16, 960]);
    expect(
      ai.profileDirections,
      everyElement('Use warm amber annotation arrows.'),
    );
  });
  test(
    'manual review width retains narrow outputs and bounds large full boards',
    () {
      expect(referenceAnimationReviewWidth(const Size(320, 180)), 320);
      expect(referenceAnimationReviewWidth(const Size(960, 540)), 960);
      expect(referenceAnimationReviewWidth(const Size(3840, 2160)), 1024);
    },
  );
  test(
    'contradictory final identity approval never commits or caches a scene',
    () async {
      board = ReferenceBoard.fromJson({
        ...board.toJson(),
        'designProfile': DesignProfile(
          id: 'strict-profile',
          name: 'Strict',
          references: [DesignReference(name: 'Identity', png: images.pixels)],
        ).toJson(),
      });
      ai.contradictProfileReview = true;
      await expectLater(prepare(), throwsFormatException);
      expect(repository.docs.values.single.animationPreparation!.scene, isNull);
      expect(
        repository.docs.values.single.animationPreparation!.pendingScene,
        isNotNull,
      );
      expect(images.generations, 0);
      expect(board.approved, true);
    },
  );
  test('pending source revision cannot change approved preparation or discard user candidate', () async {
    final approved = await prepare();
    board = board.copyWith(
      candidate: 'unapproved-user-revision',
      independentCandidate: true,
    );
    final original = jsonEncode(board.toJson());
    final cached = await prepare();
    expect(jsonEncode(cached.toJson()), jsonEncode(approved.toJson()));
    expect(images.separations, 1);
    expect(jsonEncode(board.toJson()), original);
    expect(repository.docs.values.single.boards.single.candidate, isNull);
  });
  test('explicit manual regions reject source correction without redrawing or replacing them', () async {
    board = board.copyWith(
      parts: [
        ReferencePart(
          id: 'manual-app',
          name: 'App',
          crop: const Rect.fromLTWH(0, 0, .25, 1),
          image: board.image,
          svg: await tracer.trace(images.pixels),
        ),
        ReferencePart(
          id: 'manual-package',
          name: 'Package',
          crop: const Rect.fromLTWH(.75, 0, .25, 1),
          image: board.image,
          svg: await tracer.trace(images.pixels),
        ),
      ],
    );
    final original = jsonEncode(board.toJson());
    ai.rejectSource = true;
    await expectLater(
      prepare(),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          referenceManualAnimationPreparationFailed,
        ),
      ),
    );
    expect(images.generations, 0);
    expect(images.separations, 0);
    expect(images.revisions, 0);
    expect(jsonEncode(board.toJson()), original);
    expect(repository.docs.values.single.boards.single.parts.map((p) => p.id), [
      'manual-app',
      'manual-package',
    ]);
  });
  test('manual Cubit routes only opted-in sources through shared production, preserving legacy boards', () async {
    final probe = PreparedProbe();
    final legacy = ReferenceBoard(
      id: 'old',
      title: 'Legacy',
      prompt: 'Old',
      image: board.image,
      approved: true,
      wholeSvg: '<svg xmlns="http://www.w3.org/2000/svg" width="16" height="8"><path d="M0 0H16V8H0Z"/></svg>',
    );
    repository.docs['owner'] = ReferenceDocument(
      reference: board.image,
      boards: [board, legacy],
    );
    final cubit = ReferenceCubit(
      projectId: 'owner',
      repository: repository,
      images: images,
      planner: ai,
      model: 'm',
      vectorizer: tracer,
      animationProduction: probe,
      ownsImages: false,
    );
    try {
      await cubit.load();
      final result = await cubit.prepareScenes(
        const Size(960, 540),
        separateElements: true,
      );
      expect(result, isNotNull, reason: cubit.state.message);
      expect(result!.first.id, 'independent');
      expect(probe.calls, 1);
      expect(
        result.last.graphics.where(
          (g) => g.sourceJson['FlutterConnection'] != null,
        ),
        isEmpty,
      );
      expect(repository.docs['owner']!.boards.last.image, legacy.image);
    } finally {
      await cubit.close();
    }
  });
}
