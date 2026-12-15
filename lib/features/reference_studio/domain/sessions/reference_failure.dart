part of 'reference_cubit.dart';

class _ReferenceVectorPreparationFailed implements Exception {}

class _ReferenceSeparationFailed implements Exception {}

String _referenceFailureMessage(Object error) => switch (error) {
  StudioGenerationStopped() => error.message,
  ReferenceSceneCountMismatch() => 'The plan did not match the requested scene count. Choose a count and plan again. Saved artwork is unchanged.',
  ReferenceImageFailure() => error.userMessage,
  ReferenceModelUnavailable() => 'No ChatGPT model is ready. Return to Script studio, refresh the connection and select a model. Saved artwork is unchanged.',
  _ReferenceSeparationFailed() => 'Element separation could not finish. Approved images and completed elements are saved. Continue to retry the remaining scenes.',
  _ReferenceVectorPreparationFailed() => 'SVG conversion could not finish. Saved images and completed SVG elements are preserved. Retry, or split large images into smaller regions.',
  FormatException()
      when (error.message == referenceAnimationPreparationFailed ||
              error.message == referenceManualAnimationPreparationFailed) ||
          (error.message ==
                  'Could not prepare a readable technical scene. Saved artwork is unchanged.' ||
              error.message == technicalCanvasMessage ||
              error.message ==
                  'Add reference images to this profile before using it for image generation.') =>
    error.message,
  _ => 'Could not complete this step. Saved artwork is unchanged. Check ChatGPT connection and image availability.',
};

Object _preparationFailure(Object error, ReferencePreparationStage? stage) =>
    switch (error) {
      StudioGenerationStopped() ||
      ReferenceImageFailure() ||
      ReferenceModelUnavailable() => error,
      FormatException()
          when error.message == technicalCanvasMessage ||
              error.message == referenceAnimationPreparationFailed ||
              error.message == referenceManualAnimationPreparationFailed =>
        error,
      FormatException() => _ReferenceVectorPreparationFailed(),
      _ when stage == ReferencePreparationStage.separating =>
        _ReferenceSeparationFailed(),
      _ => _ReferenceVectorPreparationFailed(),
    };
