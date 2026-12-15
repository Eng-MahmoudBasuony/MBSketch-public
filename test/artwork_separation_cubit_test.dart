import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/local_trace_svg.dart';
import 'package:mbsketch/features/reference_studio/presentation/artwork_separation/artwork_separation_cubit.dart';
import 'package:mbsketch/core/generation/contracts/reference_image_ai.dart';
import 'package:mbsketch/features/reference_studio/domain/contracts/reference_vectorizer.dart';
import 'package:mbsketch/features/reference_studio/domain/processing/reference_color_trace.dart';
import 'package:mbsketch/core/generation/contracts/studio_ai.dart';

import 'script_studio_test.dart' show FakeStudioAi;

class PixelTracer implements ReferenceVectorizer {
  int calls = 0;
  @override
  Future<String> trace(Uint8List png) async {
    calls++;
    final colors = await detailedReferenceColors(png, exactColors: true);
    return combineLocalTrace({
      'color': colors,
      'pen': '<svg><path d="M1 1L2 2"/></svg>',
      'reveal': contourPaintReveal,
    });
  }
}

class OriginalOnlyImages
    implements ReferenceImageAi, ReferenceRegionRevisionAi {
  OriginalOnlyImages(this.regionsReply);
  final List<Map<String, dynamic>> regionsReply;
  int generations = 0, revisions = 0;
  @override
  Future<bool> available() async => true;
  @override
  Future<void> cancel() async {}
  @override
  Future<void> close() async {}
  @override
  Future<Uint8List> generate({
    required String model,
    required String prompt,
    required Uint8List reference,
    Uint8List? target,
  }) async {
    generations++;
    throw StateError('Approved source must not be generated');
  }

  @override
  Future<List<Map<String, dynamic>>> regions({
    required String model,
    required Uint8List image,
  }) async => regionsReply;
  @override
  Future<List<Map<String, dynamic>>> reviseRegions({
    required String model,
    required Uint8List image,
    required String narration,
    required List<String> issues,
    required List<Map<String, dynamic>> previousRegions,
  }) async {
    revisions++;
    return regionsReply;
  }
}

class CutoutReviewer extends FakeStudioAi implements VisualStudioAi {
  bool alwaysReject = false;
  int reviews = 0;
  final reviewStarted = Completer<void>();
  Completer<Map<String, dynamic>>? blockedReview;
  @override
  Future<Map<String, dynamic>> generateVisual({
    required String instructions,
    required String prompt,
    required Map<String, dynamic> schema,
    required String model,
    required Uint8List image,
  }) async {
    reviews++;
    if (!reviewStarted.isCompleted) reviewStarted.complete();
    if (blockedReview != null) return blockedReview!.future;
    final parts = (jsonDecode(prompt)['parts'] as List).cast<Map>();
    final arrows = parts
        .where((p) => (p['name'] as String).toLowerCase().contains('arrow'))
        .map((p) => p['id'])
        .toList();
    final subject = parts.firstWhere((p) => !arrows.contains(p['id']));
    final approved =
        !alwaysReject && parts.length == 6 && (subject['crop'] as List)[2] == 1;
    return {
      'approved': approved,
      'reviewedPartIds': parts.map((p) => p['id']).toList(),
      'primaryPartId': subject['id'],
      'connectors': arrows,
      'issues': approved
          ? []
          : [
              'Keep the frame and its content intact; arrows must not own its border.',
            ],
    };
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late OriginalOnlyImages images;
  late CutoutReviewer ai;
  late PixelTracer tracer;
  late ArtworkStore art;
  late Graphic original;
  setUp(() async {
    final bytes = await File(
      'test/fixtures/independent_timing/without_pub_grouped_arrows.png',
    ).readAsBytes();
    final fixture = jsonDecode(
      await File(
        'test/fixtures/independent_timing/reported_separation_review.json',
      ).readAsString(),
    ) as Map;
    images = OriginalOnlyImages([
      for (final p in fixture['prompt']['parts'])
        {
          'name': p['name'],
          'x': p['crop'][0],
          'y': p['crop'][1],
          'width': p['crop'][2],
          'height': p['crop'][3],
          'contours': p['contours'],
        },
    ]);
    ai = CutoutReviewer();
    tracer = PixelTracer();
    art = ArtworkStore();
    original = Graphic(
      id: 'selected',
      name: 'Selected project illustration',
      width: 593,
      height: 519,
      duration: 6,
      svg: combineLocalTrace({
        'color': '<svg xmlns="http://www.w3.org/2000/svg" width="593" height="519" data-mbsketch-color-trace="pixel-boundary-v1"><path d="M1 1L2 2"/></svg>',
        'pen': '<svg><path d="M1 1L2 2"/></svg>',
        'reveal': contourPaintReveal,
      }),
      sourceJson: {
        'FlutterReferenceSource': {
          'png': base64Encode(bytes),
          'crop': [0, 0, 1, 1],
        },
      },
    );
  });
  tearDown(() async {
    await art.dispose();
  });
  ArtworkSeparationCubit draft() => ArtworkSeparationCubit(
    original: original,
    images: images,
    planner: ai,
    model: 'test',
    vectorizer: tracer,
    artworks: art,
  );
  test('real source proposal repairs ownership locally, merges incidental details and never generates pixels', () async {
    final cubit = draft(), before = jsonEncode(original.toJson());
    try {
      await cubit.prepare();
      expect(cubit.state.error, isEmpty);
      expect(cubit.state.parts.length, 6);
      expect(cubit.state.parts.first.crop.width, 1);
      expect(ai.reviews, 2);
      expect(images.generations, 0);
      expect(images.revisions, 0);
      expect(tracer.calls, 6);
      expect(jsonEncode(original.toJson()), before);
    } finally {
      await cubit.close();
    }
  });
  test('unresolved review is bounded and cannot trace, regenerate or replace approved artwork', () async {
    ai.alwaysReject = true;
    final cubit = draft();
    try {
      await cubit.prepare();
      expect(cubit.state.error, artworkSeparationUnsafe);
      expect(cubit.state.parts, isEmpty);
      expect(ai.reviews, 3);
      expect(images.generations, 0);
      expect(tracer.calls, 0);
    } finally {
      await cubit.close();
    }
  });
  test(
    'cancelled ownership review cannot deliver late structural parts',
    () async {
      ai.blockedReview = Completer();
      final cubit = draft();
      try {
        final work = cubit.prepare();
        while (ai.reviews == 0) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
        await cubit.cancel();
        ai.blockedReview!.complete({});
        await work;
        expect(cubit.state.parts, isEmpty);
        expect(images.generations, 0);
        expect(tracer.calls, 0);
      } finally {
        await cubit.close();
      }
    },
  );
}
