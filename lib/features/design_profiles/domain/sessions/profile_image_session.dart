import 'dart:typed_data';

import '../../../../core/generation/contracts/reference_image_ai.dart';
import '../../../../core/generation/contracts/studio_ai.dart';
import '../../../../core/generation/contracts/studio_generation_stopped.dart';
import '../design_profile.dart';
import '../generation/profile_ai_generation.dart';
import '../generation/profile_generation_errors.dart';
import '../profile_generation_failure.dart';
import '../profile_generation_journal.dart';
import '../profile_generation_snapshot.dart';

/// Owns at most one working checkpoint; providers/repository are borrowed.
/// The caller supplies its own validated candidate commit. A lease spans both
/// inference and delivery, and is released on success, failure or cancellation.
class ProfileImageSession {
  ProfileImageSession(this.repository);
  final ProfileGenerationSessionRepository? repository;
  int _epoch = 0;
  String? _scope;
  ProfileGenerationSnapshot? _working;
  void clear() {
    ++_epoch;
    _working = null;
    _scope = null;
  }

  Future<ProfileGenerationSessionInfo?> describe(String scope) async {
    if (_scope == scope && _working != null) {
      return ProfileGenerationSessionInfo.fromJson(
        _working!.toJson(inlineImages: false),
      );
    }
    return repository?.describe(scope);
  }

  Future<void> run({
    required String scope,
    required String sourceKey,
    required String intent,
    required ReferenceImageAi images,
    required StudioAi reviewer,
    required String model,
    required String prompt,
    required Uint8List reference,
    required bool Function() active,
    required Future<Uint8List> Function(Uint8List) normalize,
    required Future<void> Function(Uint8List) deliver,
    DesignProfile? profile,
    Uint8List? target,
    String effort = '',
    bool resumeOnly = false,
    bool startNew = false,
    void Function(String)? progress,
  }) async {
    final epoch = ++_epoch;
    ProfileGenerationSessionLease? lease;
    ProfileGenerationJournal? journal;
    var stage = ProfileGenerationStage.generating;
    void check() {
      if (!active()) throw const StudioGenerationStopped('stale_project');
    }

    try {
      check();
      lease = await repository?.open(scope);
      check();
      journal = ProfileGenerationJournal(
        lease,
        cached: !startNew && _scope == scope ? _working : null,
      );
      final bytes = await generateProfileImage(
        images,
        reviewer: reviewer,
        model: model,
        prompt: prompt,
        reference: reference,
        target: target,
        profile: profile,
        active: active,
        effort: effort,
        onProgress: progress,
        journal: journal,
        sourceKey: sourceKey,
        intent: intent,
        resumeOnly: resumeOnly,
        startNew: startNew,
        normalizeImage: normalize,
      );
      check();
      stage = ProfileGenerationStage.completed;
      progress?.call('Saving the reviewed image candidate…');
      try {
        await deliver(bytes);
      } catch (_) {
        check();
        final failure = ProfileGenerationFailure(
          stage,
          ProfileFailureKind.storage,
          code: 'candidate_write',
        );
        await journal.record(failure);
        throw failure;
      }
      check();
    } catch (error) {
      if (error is StudioGenerationStopped) rethrow;
      throw profileGenerationFailure(error, journal?.current?.stage ?? stage);
    } finally {
      if (epoch == _epoch && journal?.current != null) {
        _scope = scope;
        _working = journal!.current;
      }
      await lease?.close();
    }
  }
}
