import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/reference_studio/application/reviews/illustration_review.dart';
import 'package:mbsketch/features/reference_studio/application/reviews/reference_review.dart';

import 'reference_studio_test.dart' show png;
import 'video_director_tools_test.dart' show referenceStyleApproval;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'reference transport retains every candidate pixel and complete reference',
    () async {
      final candidateCodec = await instantiateImageCodec(
        await png(const Color(0xffff0000)),
        targetWidth: 480,
        targetHeight: 270,
      );
      final candidate = (await candidateCodec.getNextFrame()).image;
      try {
        final sheet = await directorReferenceReviewImage(
          candidate,
          await png(const Color(0xff0000ff)),
        );
        final codec = await instantiateImageCodec(sheet);
        try {
          final image = (await codec.getNextFrame()).image;
          try {
            expect(image.width, 960);
            expect(image.height, 270);
            final data = (await image.toByteData(
              format: ImageByteFormat.rawRgba,
            ))!;
            final original = (await candidate.toByteData(
              format: ImageByteFormat.rawRgba,
            ))!;
            for (var y = 0; y < candidate.height; y++) {
              final right = data.buffer.asUint8List(
                (y * 960 + 480) * 4,
                480 * 4,
              );
              final expected = original.buffer.asUint8List(
                y * 480 * 4,
                480 * 4,
              );
              expect(right, expected);
            }
            final centerLeft = (135 * 960 + 240) * 4;
            expect(data.getUint8(centerLeft + 2), 255);
            expect(data.getUint8(centerLeft), 0);
          } finally {
            image.dispose();
          }
        } finally {
          codec.dispose();
        }
      } finally {
        candidate.dispose();
        candidateCodec.dispose();
      }
    },
  );

  test(
    'reference evidence is mandatory and contradictory approvals fail closed',
    () {
      final approval = {
        'approved': true,
        'reviewedGraphicIds': ['a', 'b'],
        'issues': <String>[],
        'content': {
          'claims': [],
          'noClaimGraphicIds': ['a', 'b'],
        },
        'referenceStyle': referenceStyleApproval,
      };
      validateDirectorIllustrationReview(approval, {
        'a',
        'b',
      }, requireReference: true);
      for (final style in [
        null,
        {},
        {
          ...referenceStyleApproval,
          'referenceTraits': ['only one'],
        },
        {...referenceStyleApproval, 'approved': false},
        {
          ...referenceStyleApproval,
          'issues': ['Unmatched style'],
        },
        {
          ...referenceStyleApproval,
          'candidateEvidence': ['', 'incomplete'],
        },
      ]) {
        expect(
          () => validateDirectorIllustrationReview(
            {...approval, 'referenceStyle': style},
            {'a', 'b'},
            requireReference: true,
          ),
          throwsFormatException,
        );
      }
      final rejection = {
        ...referenceStyleApproval,
        'approved': false,
        'issues': ['Unreadable mixed-direction sentence'],
      };
      expect(
        hasValidDirectorReferenceReview(rejection, [
          'Unreadable mixed-direction sentence',
        ]),
        true,
      );
      expect(hasValidDirectorReferenceReview(rejection, []), false);
      // Existing callers without a reference retain the established protocol.
      validateDirectorIllustrationReview(
        {...approval}..remove('referenceStyle'),
        {'a', 'b'},
      );
    },
  );
}
