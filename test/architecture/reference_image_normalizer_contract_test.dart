import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/raster_artwork.dart';
import 'package:mbsketch/core/media/images/reference_analysis_image_limits.dart';
import 'package:mbsketch/core/media/images/reference_analysis_image_normalizer.dart';
import 'package:mbsketch/features/design_profiles/data/design_reference_importer.dart';
import 'package:mbsketch/features/reference_studio/application/processing/reference_image_normalizer.dart'
    as full_resolution;
import 'package:mbsketch/features/video_director/data/director_images.dart';
import 'package:mbsketch/features/video_director/domain/director_reference.dart';

Future<Uint8List> png(int width, int height) async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawColor(const ui.Color(0xff1967d2), ui.BlendMode.src);
  final picture = recorder.endRecording();
  try {
    final image = await picture.toImage(width, height);
    try {
      final data = (await image.toByteData(format: ui.ImageByteFormat.png))!;
      return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    } finally {
      image.dispose();
    }
  } finally {
    picture.dispose();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'Director and profile import share bounded PNG bytes and legacy limits',
    () async {
      final source = await png(2048, 8);
      final original = Uint8List.fromList(source);
      final normalized = await normalizeReferenceAnalysisImage(source);
      final director = await const DirectorImages().normalize(
        DirectorImageRole.style,
        'Reference',
        source,
      );
      final profile = await const DesignReferenceImporter().import(
        'Reference',
        source,
      );
      expect(director.png, normalized);
      expect(profile.png, normalized);
      expect(source, original);
      expect(rasterDimensions(normalized), const ui.Size(1024, 4));
      expect(director.role, DirectorImageRole.style);
      expect(director.name, profile.name);
      expect(directorImageByteLimit, referenceAnalysisImageByteLimit);
      expect(directorImagePixelLimit, referenceAnalysisImagePixelLimit);
      expect(directorAnalysisEdge, referenceAnalysisImageEdge);
    },
  );

  test(
    'analysis bounds and full-resolution artwork import keep distinct policies',
    () async {
      final source = await png(2048, 8);
      final original = Uint8List.fromList(source);
      final analysis = await normalizeReferenceAnalysisImage(source);
      final artwork = await full_resolution.normalizeReferenceImage(source);
      expect(rasterDimensions(analysis), const ui.Size(1024, 4));
      expect(rasterDimensions(artwork), const ui.Size(2048, 8));
      expect(source, original);
      expect(referenceAnalysisImageByteLimit, 10 * 1024 * 1024);
      expect(full_resolution.referenceImageByteLimit, 40000000);
      expect(
        full_resolution.referenceImagePixelLimit,
        referenceAnalysisImagePixelLimit,
      );
    },
  );

  test(
    'shared callers reject empty, malformed and oversized source bytes',
    () async {
      final invalid = [
        Uint8List(0),
        Uint8List.fromList([1, 2, 3]),
        Uint8List(referenceAnalysisImageByteLimit + 1),
      ];
      for (final bytes in invalid) {
        await expectLater(
          normalizeReferenceAnalysisImage(bytes),
          throwsFormatException,
        );
        await expectLater(
          const DirectorImages().normalize(
            DirectorImageRole.style,
            'Reference',
            bytes,
          ),
          throwsFormatException,
        );
        await expectLater(
          const DesignReferenceImporter().import('Reference', bytes),
          throwsFormatException,
        );
      }
    },
  );

  test(
    'declared pixels above the existing limit fail before native decode',
    () async {
      final source = await png(2, 2);
      final oversized = Uint8List.fromList(source);
      final header = ByteData.sublistView(oversized);
      header.setUint32(16, 4001);
      header.setUint32(20, 4001);
      await expectLater(
        normalizeReferenceAnalysisImage(oversized),
        throwsFormatException,
      );
      await expectLater(
        const DirectorImages().normalize(
          DirectorImageRole.style,
          'Reference',
          oversized,
        ),
        throwsFormatException,
      );
      await expectLater(
        const DesignReferenceImporter().import('Reference', oversized),
        throwsFormatException,
      );
    },
  );
}
