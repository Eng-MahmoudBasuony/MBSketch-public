import 'package:mbsketch/core/generation/domain/illustration_relationship_contract.dart'
    as relationship;
import 'package:mbsketch/features/reference_studio/domain/reference_region_policy.dart'
    as regions;
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/generation/contracts/studio_ai.dart' as shared;
import 'package:mbsketch/core/generation/contracts/studio_generation_stopped.dart'
    as stopped;
import 'package:mbsketch/core/generation/domain/studio_design.dart' as design;
import 'package:mbsketch/features/script_studio/data/studio_ai.dart' as legacy;
import 'package:mbsketch/features/script_studio/domain/studio_design.dart'
    as legacy_design;
import 'package:mbsketch/features/script_studio/domain/studio_generation_stopped.dart'
    as legacy_stopped;
import 'package:mbsketch/features/reference_studio/application/reviews/illustration_review.dart'
    as review;
import 'package:mbsketch/features/reference_studio/domain/illustration_review_contract.dart'
    as contract;
import 'package:mbsketch/features/video_director/application/director_illustration_review.dart'
    as legacy_review;
import 'package:mbsketch/features/video_director/domain/director_protocol.dart'
    as protocol;

void main() {
  test(
    'feature entry points preserve the shared contract and exception identity',
    () {
      expect(
        identical(
          const shared.StudioConnection(),
          const legacy.StudioConnection(),
        ),
        isTrue,
      );
      const failure = stopped.StudioGenerationStopped('operation_limit');
      expect(failure, isA<legacy_stopped.StudioGenerationStopped>());
      expect(failure.message, 'operation_limit');
    },
  );

  test('shared style vocabulary retains legacy JSON and defaults', () {
    const original = legacy_design.StudioDesign();
    expect(original, isA<design.StudioDesign>());
    expect(
      design.StudioDesign.fromJson(original.toJson()).toJson(),
      original.toJson(),
    );
    expect(design.StudioDesign.fromJson(null).toJson(), original.toJson());
    expect(design.studioStyles, legacy_design.studioStyles);
    expect(
      () => design.StudioDesign.fromJson({'style': 'unknown'}),
      throwsFormatException,
    );
  });

  test('reference review compatibility entry points keep typed rejection contracts', () {
    final failure = review.DirectorIllustrationRejected([
      'Missing relationship',
    ]);
    expect(failure, isA<legacy_review.DirectorIllustrationRejected>());
    expect(failure.issues, ['Missing relationship']);
    expect(() => failure.issues.add('mutation'), throwsUnsupportedError);
    expect(
      contract.directorSeparationRejected,
      protocol.directorSeparationRejected,
    );
    expect(
      relationship.explanatoryConnectorContract,
      regions.explanatoryConnectorContract,
    );
  });
}
