import 'dart:typed_data';

import '../../../../core/generation/contracts/reference_image_ai.dart';
import '../../../../core/generation/contracts/studio_ai.dart';
import '../../../design_profiles/domain/design_profile.dart';
import '../../../design_profiles/domain/profile_generation_failure.dart';
import '../../../design_profiles/domain/profile_generation_snapshot.dart';
import '../../../design_profiles/domain/sessions/profile_image_session.dart';
import '../reference_document.dart';
import '../reference_generation_identity.dart';

/// One checkpoint owner per reference draft. The image provider and reviewer
/// are borrowed. Cancellation invalidates the checkpoint without closing them.
final class ReferenceGenerationSessions {
  ReferenceGenerationSessions({
    required ProfileGenerationSessionRepository? repository,
    required this.scope,
    required this.images,
    required this.reviewer,
    required this.active,
    required this.normalize,
    required this.onProgress,
    required this.onRefresh,
    required this.onFailure,
  }) : _session = ProfileImageSession(repository);

  final ProfileImageSession _session;
  final String scope;
  final ReferenceImageAi images;
  final StudioAi reviewer;
  final bool Function() active;
  final Future<Uint8List> Function(Uint8List) normalize;
  final void Function(String) onProgress;
  final void Function(String, ProfileGenerationSessionInfo) onRefresh;
  final void Function(ProfileGenerationFailure) onFailure;

  void clear() => _session.clear();

  String _key(String subject) => '$scope:$subject';

  Future<void> generate({
    required String model,
    required String prompt,
    required Uint8List reference,
    required String subject,
    required String sourceKey,
    required String intent,
    required Future<void> Function(Uint8List) deliver,
    Uint8List? target,
    DesignProfile? profile,
    bool resumeOnly = false,
    bool startNew = false,
  }) async {
    try {
      await _session.run(
        scope: _key(subject),
        sourceKey: sourceKey,
        intent: intent,
        images: images,
        reviewer: reviewer,
        model: model,
        prompt: prompt,
        reference: reference,
        target: target,
        profile: profile,
        active: active,
        normalize: normalize,
        deliver: deliver,
        resumeOnly: resumeOnly,
        startNew: startNew,
        progress: (message) {
          if (active()) onProgress(message);
        },
      );
    } finally {
      // A failed generation can still leave a resumable checkpoint.
      if (active()) await _refresh(subject);
    }
  }

  Future<void> _refresh(String subject) async {
    try {
      final info = await _session.describe(_key(subject));
      if (active() && info != null) onRefresh(subject, info);
    } on ProfileGenerationFailure catch (error) {
      if (active()) onFailure(error);
    }
  }

  Future<Map<String, ProfileGenerationSessionInfo>?> load(
    ReferenceDocument document, {
    required bool Function() isCurrent,
  }) async {
    final infos = <String, ProfileGenerationSessionInfo>{};
    for (final board in document.boards) {
      for (final subject in [
        referenceBoardGenerationSubject(board.id),
        for (final part in board.parts)
          referencePartGenerationSubject(board.id, part.id),
      ]) {
        if (!isCurrent()) return null;
        try {
          final info = await _session.describe(_key(subject));
          if (info != null) infos[subject] = info;
        } on ProfileGenerationFailure catch (error) {
          infos[subject] = ProfileGenerationSessionInfo(
            sourceKey: referenceGenerationSourceKey(document, board),
            intent: '',
            stage: error.stage,
            imagesRequested: 0,
            imagesCompleted: 0,
            textRequests: 0,
            failure: error,
          );
        }
      }
    }
    return isCurrent() ? infos : null;
  }
}
