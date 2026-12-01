import 'dart:ui';

import '../../../../core/document/domain/project.dart';
import '../../domain/reference_document.dart';

/// Preparation borrows the caller's source and returns an uncommitted scene.
abstract interface class ReferenceAnimationPreparer {
  Future<Scene> prepare({
    required String projectId,
    required ReferenceBoard board,
    required String reference,
    required Size canvas,
    required String model,
    required bool Function() active,
    void Function(ReferenceAnimationStep)? progress,
  });
}

// Shared preparation progress, independent of widgets and document history.
enum ReferenceAnimationStep {
  separating('Separating complete subjects…'),
  reviewing('Reviewing independent source elements…'),
  converting('Converting completed elements…'),
  connecting('Preparing independent native connectors…'),
  correcting('Correcting the isolated scene draft…'),
  finalReview('Reviewing the connected scene…');

  const ReferenceAnimationStep(this.label);
  final String label;
}
