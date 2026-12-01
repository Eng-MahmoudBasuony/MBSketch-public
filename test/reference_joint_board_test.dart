import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/reference_studio/application/reference_cubit.dart';
import 'package:mbsketch/features/reference_studio/application/processing/reference_cutout.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_document.dart';
import 'package:mbsketch/features/reference_studio/data/reference_vectorizer_io.dart';

import 'reference_cutout_test.dart' show RecordingTracer;
import 'reference_studio_test.dart' as helpers;
import 'script_studio_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('24 outlined board elements add successfully with reversible source and cached SVG', () async {
    final bytes = File('test/fixtures/reference_joint/board.png')
        .readAsBytesSync();
    final png = base64Encode(bytes);
    final definitions = jsonDecode(
      File('test/fixtures/reference_joint/parts.json').readAsStringSync(),
    ) as List;
    final repo = helpers.MemoryReferenceRepository()
      ..doc = ReferenceDocument(
        reference: png,
        boards: [
          ReferenceBoard(
            id: 'board',
            title: 'Pub board',
            prompt: '',
            image: png,
            approved: true,
          ),
        ],
      );
    final tracer = RecordingTracer();
    final native = Platform.environment['NATIVE_EXPORT_TEST'] == 'true';
    final support = await Directory.systemTemp.createTemp('joint-board-test-');
    addTearDown(() => support.delete(recursive: true));
    final c = ReferenceCubit(
      projectId: 'test',
      repository: repo,
      images: helpers.FakeImages(bytes),
      planner: FakeStudioAi(),
      model: 'test',
      vectorizer: native
          ? LocalReferenceVectorizer(supportDirectory: support)
          : tracer,
    );
    addTearDown(c.close);
    await c.load();
    final parts = <ReferencePart>[];
    for (var i = 0; i < definitions.length; i++) {
      final p = definitions[i], rect = p['crop'];
      final crop = Rect.fromLTWH(rect[0], rect[1], rect[2], rect[3]);
      final raw = await c.cropImage(png, crop),
          contours = readCutoutContours(p['contours']);
      parts.add(
        ReferencePart(
          id: '$i',
          name: p['name'],
          crop: crop,
          cutoutSource: base64Encode(raw),
          contours: contours,
          image: base64Encode(await isolateReferencePixels(raw, contours)),
        ),
      );
    }
    repo.doc = repo.doc!.copyWith(
      boards: [repo.doc!.boards.single.copyWith(parts: parts)],
    );
    await c.load();
    final scenes = await c.prepareScenes(const Size(1672, 941));
    expect(scenes, isNotNull, reason: c.state.message);
    expect(scenes!.single.graphics.length, 24);
    final resolved = c.state.document.boards.single;
    expect(resolved.cutoutSignature, isNotNull);
    for (var i = 0; i < parts.length; i++) {
      expect(resolved.parts[i].cutoutSource, parts[i].cutoutSource);
      expect(resolved.parts[i].crop, parts[i].crop);
      expect(resolved.parts[i].svg, isNotNull);
      expect(resolved.parts[i].svg, isNot(contains('<image')));
    }
    final saved = c.state.document.encode();
    expect(await c.prepareScenes(const Size(1672, 941)), isNotNull);
    expect(c.state.document.encode(), saved);
    if (!native) expect(tracer.inputs.length, 24);
  }, timeout: const Timeout(Duration(minutes: 5)));
}
