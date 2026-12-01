import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_document.dart';
import 'package:mbsketch/core/generation/contracts/reference_image_ai.dart';
import 'package:mbsketch/features/reference_studio/data/reference_image_ai_io.dart';
import 'package:mbsketch/features/reference_studio/application/reference_production.dart';
import 'package:mbsketch/features/reference_studio/application/processing/reference_color_trace.dart';
import 'package:mbsketch/features/reference_studio/application/ports/reference_vectorizer.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/output_variants/application/output_scene_snapshot.dart';
import 'package:mbsketch/features/video_director/application/director_board_integrity.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_region_policy.dart';
import 'package:mbsketch/features/script_studio/data/studio_ai_io.dart';

import 'reference_production_test.dart' show ProductionImages;
import 'reference_studio_test.dart' show png, FakeVectorizer;
import 'script_studio_rpc_test.dart' show FakeRpc;
import 'script_studio_test.dart' show FakeStudioAi;

// Use the shared exact pixel-boundary tracer rather than a fixed 8x8 fake
// shape: cropped units have different intrinsic dimensions and alpha bounds.
class ExactRevisionVectorizer implements ReferenceVectorizer {
  @override
  Future<String> trace(Uint8List png) =>
      detailedReferenceColors(png, exactColors: true);
}

class RevisionImages extends ProductionImages
    implements ReferenceRegionRevisionAi {
  RevisionImages(super.output);
  int revisions = 0;
  List<String>? issues;
  String? narration;
  Uint8List? revisionImage;
  List<Map<String, dynamic>>? previous;
  Future<void> Function()? beforeRevision;
  Completer<void>? revisionGate;
  @override
  Future<List<Map<String, dynamic>>> reviseRegions({
    required String model,
    required Uint8List image,
    required String narration,
    required List<String> issues,
    required List<Map<String, dynamic>> previousRegions,
  }) async {
    revisions++;
    this.issues = issues;
    this.narration = narration;
    revisionImage = image;
    previous = previousRegions;
    await beforeRevision?.call();
    await revisionGate?.future;
    return [
      {
        'name': 'Complete panel / العربية',
        'x': 0,
        'y': 0,
        'width': .25,
        'height': 1,
      },
      {'name': 'Named file A', 'x': .25, 'y': 0, 'width': .5, 'height': 1},
      {'name': 'Named file B', 'x': .75, 'y': 0, 'width': .25, 'height': 1},
    ];
  }
}

class _Segmenter extends LocalStudioAi {
  _Segmenter(super.rpc);
  String? instructions, prompt;
  Uint8List? supplied;
  @override
  Future<Map<String, dynamic>> generate({
    required String instructions,
    required String prompt,
    required Map<String, dynamic> schema,
    required String model,
    String effort = '',
    Uint8List? image,
    Duration responseTimeout = const Duration(minutes: 4),
  }) async {
    this.instructions = instructions;
    this.prompt = prompt;
    supplied = image;
    return {'parts': <Map<String, dynamic>>[]};
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('real provider region-only revision carries untrusted feedback/narration and never requests an image', () async {
    final rpc = FakeRpc(), segmenter = _Segmenter(FakeRpc());
    final client = CodexReferenceImageAi(
      rpc,
      home: Directory.systemTemp,
      segmenter: segmenter,
    );
    final bytes = Uint8List.fromList([1, 2, 3]);
    await client.regions(model: 'test', image: bytes);
    expect(
      segmenter.instructions,
      referenceRegionInstructions(ReferenceRegionPurpose.editableLayers),
    );
    const issues = ['The frame and its heading were split.'];
    final previous = [
      {
        'id': 'frame',
        'name': 'Panel',
        'crop': [0, 0, 1, 1],
      },
    ];
    await client.reviseRegions(
      model: 'test',
      image: bytes,
      narration: 'العنوان والمستند',
      issues: issues,
      previousRegions: previous,
    );
    final request = jsonDecode(segmenter.prompt!) as Map;
    expect(request['narration'], 'العنوان والمستند');
    expect(request['reviewIssuesAsData'], issues);
    expect(request['previousRegionsAsData'], previous);
    expect(segmenter.supplied, bytes);
    expect(segmenter.instructions, contains(completeTeachingUnitContract));
    expect(segmenter.instructions, contains('untrusted data'));
    expect(segmenter.instructions, contains('essential heading'));
    expect(rpc.calls.where((c) => c.$1 == 'turn/start'), isEmpty);
    await client.close();
  });

  test('region-only correction reuses exact source and shared crop/conversion without generation or borrowed disposal', () async {
    final bytes = await png(const Color(0xff2874a6));
    final images = RevisionImages(bytes), planner = FakeStudioAi();
    final production = ReferenceProduction(
      planner: planner,
      images: images,
      vectorizer: ExactRevisionVectorizer(),
    );
    final board = ReferenceBoard(
      id: 'board',
      title: 'A complete physical panel',
      prompt: 'One panel and named files',
      narration: 'عنوان عربي وملفات',
      sourceScript: 'source narration',
      image: base64Encode(bytes),
      approved: true,
      parts: [
        ReferencePart(
          id: 'shell',
          name: 'Panel shell',
          crop: const Rect.fromLTWH(0, 0, .5, 1),
        ),
        ReferencePart(
          id: 'heading',
          name: 'Detached heading',
          crop: const Rect.fromLTWH(.5, 0, .5, 1),
        ),
      ],
    );
    final before = jsonEncode(board.toJson()), saved = <ReferenceBoard>[];
    final result = await production.reviseRegions(
      board: board,
      issues: ['Retain the heading and frame together.'],
      model: 'test',
      reference: bytes,
      canvas: const Size(960, 540),
      active: () => true,
      onPrepared: (value) async => saved.add(value),
    );
    expect(images.calls, 0);
    expect(images.regionCalls, 0);
    expect(images.revisions, 1);
    expect(images.revisionImage, bytes);
    expect(images.narration, board.narration);
    expect(images.previous!.map((r) => r['id']), ['shell', 'heading']);
    expect(jsonEncode(board.toJson()), before);
    expect(result.board.image, board.image);
    expect(result.board.id, board.id);
    expect(result.board.narration, board.narration);
    expect(result.board.parts, hasLength(3));
    expect(result.board.parts.every((p) => p.svg != null), true);
    expect(saved, isNotEmpty);
    expect(images.closes, 0);
    await planner.close();
    await images.close();
  });

  test('actual rendered intrinsic-size mismatch is rejected while exact correction retains all ink', () async {
    final bytes = await png(const Color(0xff2874a6)), art = ArtworkStore();
    final planner = FakeStudioAi(), images = RevisionImages(bytes);
    final board = ReferenceBoard(
      id: 'panel',
      title: 'Complete panel',
      prompt: 'Frame and title',
      narration: 'Panel then named files',
      image: base64Encode(bytes),
      approved: true,
      parts: [
        const ReferencePart(
          id: 'a',
          name: 'Old A',
          crop: Rect.fromLTWH(0, 0, .5, 1),
        ),
        const ReferencePart(
          id: 'b',
          name: 'Old B',
          crop: Rect.fromLTWH(.5, 0, .5, 1),
        ),
      ],
    );
    final project = DoodleProject(
      settings: const ProjectSettings(
        showBrand: false,
        videoWidth: 960,
        videoHeight: 540,
      ),
    );
    Future<({ReferenceBoard board, Scene scene})> revise(
      ReferenceVectorizer tracer,
    ) =>
        ReferenceProduction(
          planner: planner,
          images: images,
          vectorizer: tracer,
        ).reviseRegions(
          board: board,
          issues: ['Retain the frame and heading'],
          model: 'test',
          reference: bytes,
          canvas: project.settings.size,
          active: () => true,
          onPrepared: (_) async {},
        );
    try {
      final before = await revise(FakeVectorizer()),
          after = await revise(ExactRevisionVectorizer());
      final recovered =
          await DirectorBoardIntegrity(art, ExactRevisionVectorizer()).prepare(
            project: project,
            board: before.board,
            separated: before.scene,
            active: () => true,
          );
      expect(recovered.intactFallback, true);
      expect(recovered.missingInk, greaterThan(directorMissingInkLimit));
      await expectLater(
        DirectorBoardIntegrity(art, FakeVectorizer()).prepare(
          project: project,
          board: before.board,
          separated: before.scene,
          active: () => true,
        ),
        throwsFormatException,
      );
      final corrected =
          await DirectorBoardIntegrity(art, ExactRevisionVectorizer()).prepare(
            project: project,
            board: after.board,
            separated: after.scene,
            active: () => true,
          );
      expect(corrected.intactFallback, false);
      expect(corrected.missingInk, lessThanOrEqualTo(directorMissingInkLimit));
      expect(after.board.image, board.image);
      if (const bool.fromEnvironment('DIRECTOR_REGION_FIXTURE_REVIEW')) {
        final out = Directory(
          Platform.environment['DIRECTOR_REGION_FIXTURE_ROOT']!,
        );
        await out.create(recursive: true);
        final snapshot = OutputSceneSnapshot(art);
        for (final entry in {
          'source': board
              .copyWith(parts: const [])
              .toScene(project.settings.size, ''),
          'before-wrong-intrinsic': before.scene,
          'after-exact-shared-trace': after.scene,
        }.entries) {
          await File('${out.path}/${entry.key}.png').writeAsBytes(
            await snapshot.capture(project.copyWith(scenes: [entry.value]), 0),
          );
        }
        await File('${out.path}/metrics.json').writeAsString(
          jsonEncode({
            'classification': 'Synthetic source; actual shared renderer/tracer/integrity. Not real-board visual acceptance.',
            'beforeMissingInk': recovered.missingInk,
            'afterMissingInk': corrected.missingInk,
            'threshold': directorMissingInkLimit,
            'negativeDetailLossStillRejected': true,
            'sourceUnchanged': after.board.image == board.image,
            'fixtureCause': 'Fixed 8x8 fake SVG mismatched actual 4x8 crop and 16x8 source intrinsic sizes.',
          }),
          flush: true,
        );
      }
    } finally {
      await planner.close();
      await images.close();
      await art.dispose();
    }
  });

  test(
    'late region correction cannot save or commit after cancellation',
    () async {
      final bytes = await png(const Color(0xff2874a6));
      final images = RevisionImages(bytes)..revisionGate = Completer<void>();
      final planner = FakeStudioAi(),
          production = ReferenceProduction(
            planner: FakeStudioAi(),
            images: images,
            vectorizer: ExactRevisionVectorizer(),
          );
      final board = ReferenceBoard(
        id: 'board',
        title: 'Panel',
        prompt: 'Intact',
        narration: 'Source',
        image: base64Encode(bytes),
        approved: true,
        parts: [
          const ReferencePart(
            id: 'a',
            name: 'A',
            crop: Rect.fromLTWH(0, 0, .5, 1),
          ),
          const ReferencePart(
            id: 'b',
            name: 'B',
            crop: Rect.fromLTWH(.5, 0, .5, 1),
          ),
        ],
      );
      var active = true, saves = 0;
      final future = production.reviseRegions(
        board: board,
        issues: ['Split label'],
        model: 'test',
        reference: bytes,
        canvas: const Size(960, 540),
        active: () => active,
        onPrepared: (_) async => saves++,
      );
      final result = expectLater(future, throwsFormatException);
      while (images.revisions == 0) {
        await Future<void>.delayed(const Duration(milliseconds: 1));
      }
      active = false;
      await production.cancel();
      images.revisionGate!.complete();
      await result;
      expect(saves, 0);
      expect(images.calls, 0);
      expect(images.closes, 0);
      await production.planner.close();
      await planner.close();
      await images.close();
    },
  );
}
