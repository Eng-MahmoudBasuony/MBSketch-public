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
}
