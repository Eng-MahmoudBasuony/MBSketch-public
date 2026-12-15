part of 'profile_ai_generation.dart';

extension _ReviewCycle on _ProfileGenerationEngine {
  Future<void> _advanceReview() async {
    final state = saved.current!;
    final review = parseReview(state.review!);
    if (review.matches) {
      await persist(
        state.copyWith(
          stage: ProfileGenerationStage.ready,
          inFlight: false,
          clearFailure: true,
        ),
      );
      return;
    }
    final previous = state.bestReview == null
        ? null
        : parseReview(state.bestReview!);
    final replace =
        previous == null || review.failures.length <= previous.failures.length;
    final history = state.history;
    if (!history.any((h) => h['attempt'] == state.imagesCompleted)) {
      history.add({
        'attempt': state.imagesCompleted,
        'review': review.toJson(),
        'failedDimensions': review.failures,
        'correction': review.correction,
      });
    }
    final replan =
        state.imagesCompleted == profileFocusedCorrectionLimit + 1 &&
        state.repairPlan == null;
    await persist(
      state.copyWith(
        bestCandidate: replace ? state.candidate : state.bestCandidate,
        bestReview: replace ? review.toJson() : state.bestReview,
        history: history,
        inFlight: false,
        stage: replan
            ? ProfileGenerationStage.replanning
            : ProfileGenerationStage.generating,
      ),
    );
    if (state.imagesRequested >= profileGenerationHistoryLimit) {
      final best = parseReview(saved.current!.bestReview!);
      await saved.record(
        ProfileGenerationFailure(
          stage,
          ProfileFailureKind.quality,
          code: 'quality_unresolved',
        ),
      );
      throw ProfileVisualReviewStopped(best);
    }
  }

  Future<void> _requestText(bool reviewing) async {
    var state = saved.current!;
    onProgress?.call(
      reviewing ? profileReviewProgressMessage : profileReplanProgressMessage,
    );
    final attemptKey =
        '${reviewing ? 'review' : 'replan'}:${state.imagesCompleted}';
    for (
      var localAttempt = 0;
      localAttempt < profileGenerationTextAttempts;
      localAttempt++
    ) {
      checkActive();
      state = saved.current!;
      if (state.textAttempts.values.fold<int>(0, (a, b) => a + b) >=
          profileGenerationTextRequestLimit) {
        throw ProfileGenerationFailure(
          stage,
          ProfileFailureKind.budget,
          code: 'text_request_limit',
        );
      }
      final best = state.bestReview == null
          ? null
          : parseReview(state.bestReview!);
      await persist(
        state.copyWith(
          textAttempts: {
            ...state.textAttempts,
            attemptKey: (state.textAttempts[attemptKey] ?? 0) + 1,
          },
          inFlight: true,
        ),
      );
      try {
        final response = await generateProfileJson(
          reviewer,
          profile: profile,
          model: model,
          effort: effort,
          instructions: reviewing
              ? _profileReviewInstructions
              : _profileRepairInstructions,
          prompt: jsonEncode({
            'task': reviewing
                ? 'profileVisualReview'
                : 'profileVisualRepairPlan',
            'originalRequest': prompt,
            if (!reviewing) 'reviewHistory': state.history,
            if (!reviewing) 'bestCandidateRemainingFailures': best!.failures,
            if (!reviewing) 'preserveTargetFraming': target != null,
            if (state.failure?.kind == ProfileFailureKind.invalidResponse)
              'repairInvalidResponse': {
                'code': state.failure!.code,
                'instruction': 'Re-evaluate the attached pixels and return a complete schema-valid response. Include every required reference and dimension, and a unique actionable repair for each remaining failed dimension.',
                if (!reviewing)
                  'requiredFailedDimensions': best!.failures.keys.toList(),
              },
            'contextImagesAfterReferences': [
              if (target != null)
                'original edit target, preserve requested scope',
              reviewing
                  ? 'candidate to evaluate, final image'
                  : 'best candidate to repair, final image',
            ],
          }),
          schema: reviewing
              ? profileVisualReviewSchema
              : profileVisualRepairSchemaFor(best!),
          contextImages: [
            ?target,
            reviewing ? state.candidate! : state.bestCandidate!,
          ],
        );
        checkActive();
        if (reviewing) {
          final review = parseReview(response);
          await persist(
            saved.current!.copyWith(
              review: review.toJson(),
              inFlight: false,
              clearFailure: true,
            ),
          );
        } else {
          final plan = ProfileVisualRepairPlan.fromJson(response, best!);
          await persist(
            saved.current!.copyWith(
              repairPlan: plan.toJson(),
              repairReview: best.toJson(),
              stage: ProfileGenerationStage.generating,
              inFlight: false,
              clearFailure: true,
            ),
          );
        }
        break;
      } catch (error) {
        checkActive();
        if (error is StudioGenerationStopped &&
            error is! ProfileGenerationFailure) {
          rethrow;
        }
        final failure = error is ProfileGenerationFailure
            ? error
            : error is FormatException
            ? ProfileGenerationFailure(
                stage,
                ProfileFailureKind.invalidResponse,
                code: reviewing ? 'review_schema' : 'repair_schema',
              )
            : profileGenerationFailure(error, stage);
        if (failure.kind == ProfileFailureKind.storage) throw failure;
        await saved.record(failure);
        if (!profileMayRecoverAutomatically(failure) ||
            localAttempt + 1 >= profileGenerationTextAttempts) {
          throw failure;
        }
      }
    }
  }
}
