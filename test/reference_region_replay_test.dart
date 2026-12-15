import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/reference_studio/domain/sessions/reference_cubit.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_region_policy.dart';

import 'reference_studio_test.dart' show FakeImages, MemoryReferenceRepository;
import 'script_studio_test.dart' show FakeStudioAi;
import 'support/reference_region_replay.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('actual PNG normalization changes encoder bytes; replay uses the identical normalized region input', () async {
    final raw = await File(
      'test/fixtures/reference_context/contained_folder_units.png',
    ).readAsBytes();
    final studio = ReferenceCubit(
      projectId: 'normalization',
      repository: MemoryReferenceRepository(),
      images: FakeImages(raw),
      planner: FakeStudioAi(),
      model: 'test',
    );
    addTearDown(studio.close);
    final normalized = await studio.normalize(raw);
    expect(
      sha256.convert(raw).toString(),
      isNot(sha256.convert(normalized).toString()),
    );
    Future<String> pixels(Uint8List bytes) async {
      final codec = await instantiateImageCodec(bytes);
      final image = (await codec.getNextFrame()).image;
      codec.dispose();
      try {
        return sha256
            .convert(
              (await image.toByteData(format: ImageByteFormat.rawRgba))!.buffer
                  .asUint8List(),
            )
            .toString();
      } finally {
        image.dispose();
      }
    }

    expect(await pixels(raw), await pixels(normalized));
    final root = await Directory.systemTemp.createTemp(
      'mbsketch-region-replay-test-',
    );
    addTearDown(() => root.delete(recursive: true));
    final regions = <Map<String, dynamic>>[
      {
        'name': 'Unchanged recorded unit',
        'x': .1,
        'y': .2,
        'width': .3,
        'height': .4,
      },
    ];
    await File('${root.path}/image-1.png').writeAsBytes(raw);
    await File('${root.path}/image-1-request.json')
        .writeAsString(jsonEncode({'referenceSHA256': 'reference'}));
    await File('${root.path}/ai-4-request.json').writeAsString(
      jsonEncode({
        'model': 'test',
        'instructions': referenceRegionInstructions(
          ReferenceRegionPurpose.completeTeachingUnits,
        ),
        'schema': {
          'properties': {'parts': {}},
        },
      }),
    );
    await File('${root.path}/ai-4-image.png').writeAsBytes(normalized);
    await File('${root.path}/regions-1.json')
        .writeAsString(jsonEncode(regions));
    final replay = await readReviewedRegionReplay(
      root,
      model: 'test',
      image: normalized,
      referenceSHA256: 'reference',
    );
    expect(replay.regions, regions);
    expect(
      replay.provenance['normalizedRegionInputSHA256'],
      sha256.convert(normalized).toString(),
    );
    await expectLater(
      readReviewedRegionReplay(
        root,
        model: 'test',
        image: raw,
        referenceSHA256: 'reference',
      ),
      throwsFormatException,
    );
    await expectLater(
      readReviewedRegionReplay(
        root,
        model: 'wrong',
        image: normalized,
        referenceSHA256: 'reference',
      ),
      throwsFormatException,
    );
    await expectLater(
      readReviewedRegionReplay(
        root,
        model: 'test',
        image: normalized,
        referenceSHA256: 'wrong',
      ),
      throwsFormatException,
    );
    // ignore: avoid_print
    print(
      jsonEncode({
        'rawPNG': sha256.convert(raw).toString(),
        'normalizedPNG': sha256.convert(normalized).toString(),
        'decodedPremultipliedRGBAIdentical': true,
      }),
    );
  });
}
