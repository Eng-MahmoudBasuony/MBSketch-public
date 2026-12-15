import 'dart:convert';
import 'dart:io';
import 'dart:ui';
import 'dart:typed_data';

import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/export_timeline.dart';
import 'package:mbsketch/features/reference_studio/data/reference_vectorizer_io.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:mbsketch/features/reference_studio/domain/sessions/reference_cubit.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_document.dart';

import 'reference_studio_test.dart' as helpers;
import 'script_studio_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final boardIndex in [0, 2]) {
    test(
      'constraint board $boardIndex preserves connector and caption boundaries',
      () async {
        final root = 'test/fixtures/reference_constraints';
        final bytes = File('$root/board-$boardIndex.png').readAsBytesSync();
        final png = base64Encode(bytes);
        final definitions = jsonDecode(
          File('$root/parts-$boardIndex.json').readAsStringSync(),
        ) as List;
        final parts = definitions
            .map((p) => ReferencePart.fromJson(p))
            .toList();
        final repo = helpers.MemoryReferenceRepository()
          ..doc = ReferenceDocument(
            reference: png,
            boards: [
              ReferenceBoard(
                id: 'board',
                title: 'Sequence',
                prompt: '',
                image: png,
                approved: true,
                parts: parts,
              ),
            ],
          );
        final support = await Directory.systemTemp.createTemp(
          'sequence-tracer-',
        );
        addTearDown(() => support.delete(recursive: true));
        final c = ReferenceCubit(
          projectId: 'test',
          repository: repo,
          images: helpers.FakeImages(bytes),
          planner: FakeStudioAi(),
          model: 'test',
          vectorizer:
              (const bool.fromEnvironment('NATIVE_EXPORT_TEST') ||
                  Platform.environment['NATIVE_EXPORT_TEST'] == 'true')
              ? LocalReferenceVectorizer(supportDirectory: support)
              : helpers.FakeVectorizer(),
        );
        addTearDown(c.close);
        await c.load();
        expect(
          await c.prepareScenes(const Size(1672, 941)),
          isNotNull,
          reason: c.state.message,
        );
        final board = c.state.document.boards.single;
        final evidence = Directory(
          'artifacts/reference-constraints/$boardIndex',
        );
        if (Platform.environment['REFERENCE_SEQUENCE_EVIDENCE'] == '1') {
          await evidence.create(recursive: true);
          await File('${evidence.path}/bounds.json').writeAsString(
            jsonEncode([
              for (final p in board.parts)
                {
                  'name': p.name,
                  'crop': [
                    p.crop.left,
                    p.crop.top,
                    p.crop.width,
                    p.crop.height,
                  ],
                  'original': p.originalCrop == null
                      ? null
                      : [
                          p.originalCrop!.left,
                          p.originalCrop!.top,
                          p.originalCrop!.width,
                          p.originalCrop!.height,
                        ],
                },
            ]),
          );
          for (var i = 0; i < board.parts.length; i++) {
            await File('${evidence.path}/part-$i.png')
                .writeAsBytes(base64Decode(board.parts[i].image!));
          }
        }
        if (boardIndex == 0) {
          expect(
            board.parts[2].crop.bottom,
            lessThan(.33),
            reason: 'Caption bounds must not grow into the neighbouring folder',
          );
          final frame = board.parts[9];
          final codec = await instantiateImageCodec(base64Decode(frame.image!));
          final image = (await codec.getNextFrame()).image;
          final raw = (await image.toByteData(
            format: ImageByteFormat.rawStraightRgba,
          ))!.buffer.asUint8List();
          var leakedArrow = 0;
          for (var y = 0; y < image.height; y++) {
            if ((frame.crop.top + (y + .5) / image.height * frame.crop.height) *
                    941 <
                678) {
              continue;
            }
            for (var x = 0; x < image.width; x++) {
              final n = (y * image.width + x) * 4;
              if (raw[n + 3] > 32 &&
                  raw[n] < 145 &&
                  raw[n + 1] < 145 &&
                  raw[n + 2] < 145) {
                leakedArrow++;
              }
            }
          }
          image.dispose();
          codec.dispose();
          expect(
            leakedArrow,
            0,
            reason: 'The frame must not reveal a future connector fragment',
          );
        } else {
          expect(
            board.parts[7].crop.bottom,
            lessThan(.39),
            reason: 'The label must not consume the folder tab below it',
          );
        }
        if ((const bool.fromEnvironment('NATIVE_EXPORT_TEST') ||
            Platform.environment['NATIVE_EXPORT_TEST'] == 'true')) {
          final scene = board.toScene(const ProjectSettings().size, png);
          final project = DoodleProject(
            settings: const ProjectSettings(showBrand: false),
            scenes: [scene],
          );
          final store = ArtworkStore();
          try {
            final plan = await ProjectPlan.build(project, store);
            final renderer = DoodleRenderer(store);
            Future<Uint8List> frame(
              double time,
              bool exported,
              bool hand,
            ) async {
              final recorder = PictureRecorder();
              renderer.paintProject(
                Canvas(recorder),
                const Size(960, 540),
                plan,
                time,
                hideHand: !hand,
                usePreviewCache: !exported,
                exportSample: exported
                    ? ExportSample(
                        time,
                        sceneIndex: 0,
                        sceneTime: time,
                        hideHand: !hand,
                      )
                    : null,
              );
              final picture = recorder.endRecording(),
                  image = await picture.toImage(960, 540);
              final raw = (await image.toByteData())!.buffer.asUint8List();
              if (!exported &&
                  Platform.environment['REFERENCE_SEQUENCE_EVIDENCE'] == '1') {
                await File(
                  '${evidence.path}/frame-$time-${hand ? 'hand' : 'art'}.png',
                ).writeAsBytes(
                  (await image.toByteData(format: ImageByteFormat.png))!.buffer
                      .asUint8List(),
                );
              }
              image.dispose();
              picture.dispose();
              return raw;
            }

            Uint8List? previous;
            for (final graphic in plan.segments.single.plan.graphics) {
              for (final fraction in [.25, .6, 1.0]) {
                final time =
                    graphic.start + graphic.graphic.duration * fraction;
                final preview = await frame(time, false, false);
                final exported = await frame(time, true, false);
                expect(
                  listEquals(preview, exported),
                  true,
                  reason: 'Preview/export mismatch at $time',
                );
                if (previous != null) {
                  var erased = 0;
                  bool ink(Uint8List data, int n) =>
                      data[n] < 90 && data[n + 1] < 90 && data[n + 2] < 90;
                  bool visiblePaint(Uint8List data, int n) {
                    final r = data[n], g = data[n + 1], b = data[n + 2];
                    final high = r > g ? (r > b ? r : b) : (g > b ? g : b);
                    final low = r < g ? (r < b ? r : b) : (g < b ? g : b);
                    return .2126 * r + .7152 * g + .0722 * b < 180 ||
                        high - low > 30;
                  }

                  for (var y = 1; y < 539; y++) {
                    for (var x = 1; x < 959; x++) {
                      final n = (y * 960 + x) * 4;
                      if (!ink(previous, n)) continue;
                      var retained = false;
                      for (var dy = -1; dy <= 1; dy++) {
                        for (var dx = -1; dx <= 1; dx++) {
                          retained |= visiblePaint(
                            preview,
                            ((y + dy) * 960 + x + dx) * 4,
                          );
                        }
                      }
                      if (!retained) erased++;
                    }
                  }
                  expect(
                    erased,
                    lessThanOrEqualTo(10),
                    reason: 'Earlier ink erased at $time',
                  );
                }
                previous = preview;
              }
            }
            await store.loadHands();
            for (final time in [2.8, 12.8, 20.8, 34.8]) {
              expect(
                listEquals(
                  await frame(time, false, true),
                  await frame(time, true, true),
                ),
                true,
              );
            }
          } finally {
            store.dispose();
          }
        }
        expect(board.image, png);
        expect(board.parts.map((p) => p.id), parts.map((p) => p.id));
        expect(
          board.parts.map((p) => p.originalCrop ?? p.crop),
          parts.map((p) => p.originalCrop ?? p.crop),
        );
        final saved = c.state.document.encode();
        expect(await c.prepareScenes(const Size(1672, 941)), isNotNull);
        expect(
          c.state.document.encode() == saved,
          isTrue,
          reason: 'Preparation must be idempotent',
        );
      },
      timeout: const Timeout(Duration(minutes: 5)),
    );
  }
}
