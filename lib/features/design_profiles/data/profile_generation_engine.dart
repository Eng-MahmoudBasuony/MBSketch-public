part of 'profile_ai_generation.dart';

// One operation owns transition state; the caller retains repository/provider lifetimes.
class _ProfileGenerationEngine {
  _ProfileGenerationEngine({
    required this.images,
    required this.reviewer,
    required this.model,
    required this.prompt,
    required this.reference,
    this.target,
    this.profile,
    this.active,
    this.effort = '',
    this.onProgress,
    ProfileGenerationJournal? journal,
    this.sourceKey = '',
    this.intent = '',
    this.resumeOnly = false,
    this.startNew = false,
    this.normalizeImage,
  }) : saved = journal ?? ProfileGenerationJournal(null),
       durable = journal != null;
  final ReferenceImageAi images;
  final StudioAi reviewer;
  final String model, prompt, effort, sourceKey, intent;
  final Uint8List reference;
  final Uint8List? target;
  final DesignProfile? profile;
  final bool Function()? active;
  final void Function(String)? onProgress;
  final Future<Uint8List> Function(Uint8List)? normalizeImage;
  final bool resumeOnly, startNew, durable;
  final ProfileGenerationJournal saved;
  bool get needsReview => profile?.references.isNotEmpty == true;
  int invalidImageRecoveries = 0;
  void checkActive() {
    if (active != null && !active!()) {
      throw const StudioGenerationStopped('stale_project');
    }
  }

  ProfileGenerationStage stage = ProfileGenerationStage.generating;
  Future<void> persist(ProfileGenerationSnapshot next) async {
    checkActive();
    await saved.save(next);
    checkActive();
  }

  ProfileVisualReview parseReview(Map<String, dynamic> value) =>
      ProfileVisualReview.fromJson(
        value,
        referenceCount: profile?.references.length ?? 0,
      );
  Future<Uint8List> run() async {
    checkActive();
    final key = profileGenerationDigest(
      utf8.encode(
        jsonEncode({
          'prompt': prompt,
          'model': model,
          'effort': effort,
          'profile': profile?.artworkKey,
          'reference': needsReview ? null : profileGenerationDigest(reference),
          'target': target == null ? null : profileGenerationDigest(target!),
          'source': sourceKey,
        }),
      ),
    );

    try {
      if (startNew) await saved.lease?.archive();
      var current = startNew ? null : await saved.load();
      if (current != null && current.inputKey != key) {
        if (resumeOnly) {
          throw ProfileGenerationFailure(
            current.stage,
            ProfileFailureKind.staleInput,
            code: 'input_changed',
          );
        }
        await saved.lease?.archive();
        current = null;
      }
      if (current == null) {
        if (resumeOnly) {
          throw ProfileGenerationFailure(
            stage,
            ProfileFailureKind.staleInput,
            code: 'session_missing',
          );
        }
        await persist(
          ProfileGenerationSnapshot(
            runId: profileGenerationDigest(
              List<int>.generate(32, (_) => Random.secure().nextInt(256)),
            ),
            inputKey: key,
            sourceKey: sourceKey.isEmpty ? key : sourceKey,
            prompt: prompt,
            model: model,
            effort: effort,
            intent: intent,
            requiresReview: needsReview,
          ),
        );
      } else {
        // Also retries a previously failed disk write before inference can run.
        await persist(current.copyWith(clearFailure: true));
      }
      // Check persisted protocol data before trusting a ready/repair stage.
      try {
        final state = saved.current!;
        for (final h in state.history) {
          parseReview(Map<String, dynamic>.from(h['review']));
        }
        if (state.review != null) parseReview(state.review!);
        if (state.bestReview != null) parseReview(state.bestReview!);
        if (state.repairPlan != null) {
          ProfileVisualRepairPlan.fromJson(
            state.repairPlan!,
            parseReview(state.repairReview ?? state.bestReview!),
          );
        }
      } on FormatException {
        throw ProfileGenerationFailure(
          saved.current!.stage,
          ProfileFailureKind.corruptSession,
          code: 'checkpoint_protocol',
        );
      }
      // A reviewed candidate is local data. Delivery after a disk failure must
      // remain possible offline without reconnecting or consuming inference.
      final checkpoint = saved.current!;
      if (checkpoint.stage == ProfileGenerationStage.ready ||
          checkpoint.stage == ProfileGenerationStage.completed) {
        if (checkpoint.candidate == null ||
            (needsReview &&
                (checkpoint.review == null ||
                    !parseReview(checkpoint.review!).matches))) {
          throw ProfileGenerationFailure(
            checkpoint.stage,
            ProfileFailureKind.corruptSession,
            code: 'unreviewed_ready_image',
          );
        }
        return checkpoint.candidate!;
      }
      if (needsReview && reviewer is! ReferenceStudioAi) {
        throw const StudioGenerationStopped(profileReviewUnavailableMessage);
      }
      if (durable) {
        final account = await reviewer.connect();
        checkActive();
        if (!account.signedIn) {
          throw ProfileGenerationFailure(
            saved.current!.stage,
            ProfileFailureKind.authentication,
            code: 'sign_in_required',
          );
        }
        final accountKey = profileGenerationDigest(utf8.encode(account.email));
        if (saved.current!.accountKey != null &&
            saved.current!.accountKey != accountKey) {
          throw ProfileGenerationFailure(
            saved.current!.stage,
            ProfileFailureKind.staleInput,
            code: 'account_changed',
          );
        }
        await persist(saved.current!.copyWith(accountKey: accountKey));
      }
      while (true) {
        checkActive();
        var state = saved.current!;
        stage = state.stage;
        if (stage == ProfileGenerationStage.ready ||
            stage == ProfileGenerationStage.completed) {
          if (state.candidate == null ||
              (needsReview &&
                  (state.review == null ||
                      !parseReview(state.review!).matches))) {
            throw ProfileGenerationFailure(
              stage,
              ProfileFailureKind.corruptSession,
              code: 'unreviewed_ready_image',
            );
          }
          return state.candidate!;
        }
        if (stage == ProfileGenerationStage.generating) {
          await _generate();
          continue;
        }
        if (stage == ProfileGenerationStage.validating) {
          await _validate();
          continue;
        }
        final reviewing = stage == ProfileGenerationStage.reviewing;
        if (reviewing && state.review != null) {
          await _advanceReview();
          continue;
        }
        await _requestText(reviewing);
      }
    } catch (error) {
      checkActive();
      if (error is ProfileVisualReviewStopped) rethrow;
      final failure = profileGenerationFailure(
        error,
        saved.current?.stage ?? stage,
      );
      // Do not retry a failed persistence write while handling itself. The latest
      // working snapshot remains owned by the caller for an in-process retry.
      if (failure.kind != ProfileFailureKind.storage &&
          failure.kind != ProfileFailureKind.corruptSession &&
          failure.kind != ProfileFailureKind.staleInput &&
          saved.current != null) {
        await saved.record(failure);
      }
      if (error is StudioGenerationStopped &&
          error is! ProfileGenerationFailure) {
        rethrow;
      }
      throw failure;
    }
  }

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
