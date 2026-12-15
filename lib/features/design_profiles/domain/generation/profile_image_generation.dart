part of 'profile_ai_generation.dart';

extension _ImageGeneration on _ProfileGenerationEngine {
  Future<void> _generate() async {
    var state = saved.current!;
    onProgress?.call(
      state.candidate == null
          ? 'Generating complete visual scenes…'
          : profileCorrectionProgressMessage,
    );
    var retry = 0;
    while (true) {
      state = saved.current!;
      if (state.imagesRequested >= profileGenerationHistoryLimit) {
        throw ProfileGenerationFailure(
          stage,
          ProfileFailureKind.budget,
          code: 'image_request_limit',
        );
      }
      final rebuilding =
          state.imagesCompleted == profileFocusedCorrectionLimit + 1 &&
          state.repairPlan != null;
      final best = state.bestReview == null
          ? null
          : parseReview(state.bestReview!);
      final imagePrompt = state.bestReview == null
          ? prompt
          : jsonEncode({
              'originalRequest': prompt,
              'visualReviewCorrection': best!.correction,
              'reviewHistory': state.history,
              'bestCandidateRemainingFailures': best.failures,
              if (state.repairPlan != null) 'repairPlan': state.repairPlan,
              'repairMode': rebuilding && target == null
                  ? 'reconstruct new board from repaired art direction'
                  : 'correct observed defects without regressing successful traits',
              'preserveTargetFraming': target != null,
              'correctionTargetRole': target == null
                  ? 'unapproved new board candidate'
                  : 'original subject revision target',
              'contract': target == null
                  ? 'Correct observed defects while preserving teaching content and explicit user wording. Allow composition, scale, framing and arrow changes needed to fix the unapproved board. Preserve successful functional detail.'
                  : 'Correct failed visual traits while preserving original content, target wording, framing and requested edit scope.',
            });
      await persist(
        state.copyWith(
          imagesRequested: state.imagesRequested + 1,
          inFlight: true,
          clearFailure: true,
        ),
      );
      try {
        final bytes = await _generateProfileImage(
          images,
          model: model,
          prompt: imagePrompt,
          reference: reference,
          target: target ?? (rebuilding ? null : state.bestCandidate),
          profile: profile,
        );
        checkActive();
        if (bytes.length > profileGenerationImageByteLimit) {
          throw const FormatException(
            'Image response exceeds the checkpoint limit',
          );
        }
        await persist(
          saved.current!.copyWith(
            candidate: bytes,
            inFlight: false,
            clearReview: true,
            stage: ProfileGenerationStage.validating,
            clearFailure: true,
          ),
        );
        break;
      } catch (error) {
        checkActive();
        if (error is StudioGenerationStopped &&
            error is! ProfileGenerationFailure) {
          rethrow;
        }
        final failure = profileGenerationFailure(error, stage);
        if (failure.kind == ProfileFailureKind.storage) throw failure;
        // A lost/timeout image response may already have generated remotely.
        // Keep its reservation; explicit Resume can retry without losing any
        // prior completed stage, but never silently dispatch a duplicate.
        await saved.record(failure);
        final definiteFailure =
            failure.kind == ProfileFailureKind.invalidImage ||
            failure.code == 'serverUnavailable';
        if (!definiteFailure || retry++ >= profileGenerationImageRetries) {
          throw failure;
        }
      }
    }
  }

  Future<void> _validate() async {
    final state = saved.current!;
    onProgress?.call('Checking and saving the generated image…');
    try {
      var bytes = state.candidate!;
      if (normalizeImage != null) {
        bytes = await normalizeImage!(bytes);
      } else {
        if (bytes.length < 24 ||
            bytes[0] != 137 ||
            bytes[1] != 80 ||
            bytes[2] != 78 ||
            bytes[3] != 71) {
          throw const FormatException('Invalid PNG');
        }
        final header = ByteData.sublistView(bytes);
        final w = header.getUint32(16), h = header.getUint32(20);
        if (w < 1 || h < 1 || w * h > 16000000) {
          throw const FormatException('Invalid image dimensions');
        }
      }
      checkActive();
      await persist(
        state.copyWith(
          candidate: bytes,
          imagesCompleted: state.imagesCompleted + 1,
          stage: needsReview
              ? ProfileGenerationStage.reviewing
              : ProfileGenerationStage.ready,
          inFlight: false,
          clearFailure: true,
        ),
      );
    } catch (error) {
      checkActive();
      if (error is ProfileGenerationFailure) rethrow;
      final failure = ProfileGenerationFailure(
        stage,
        ProfileFailureKind.invalidImage,
        code: 'image_decode',
      );
      await saved.record(failure);
      if (invalidImageRecoveries++ >= profileGenerationImageRetries) {
        throw failure;
      }
      await persist(
        saved.current!.copyWith(stage: ProfileGenerationStage.generating),
      );
    }
  }
}
