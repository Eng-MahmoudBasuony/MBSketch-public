import '../../../core/generation/contracts/studio_generation_stopped.dart';

enum ProfileGenerationStage {
  generating,
  validating,
  reviewing,
  replanning,
  ready,
  completed,
}

enum ProfileFailureKind {
  connection,
  timeout,
  authentication,
  usageLimit,
  invalidResponse,
  requestRejected,
  invalidImage,
  storage,
  corruptSession,
  staleInput,
  busy,
  budget,
  cancelled,
  quality,
  unexpected,
}

/// Only typed, bounded diagnostics leave inference. Never expose raw provider
/// errors, credentials, prompts or response bodies through error messages.
class ProfileGenerationFailure extends StudioGenerationStopped {
  ProfileGenerationFailure(
    this.stage,
    this.kind, {
    this.code = '',
    bool? recoveryAvailable,
  }) : recoveryAvailable =
           recoveryAvailable ??
           !{
             ProfileFailureKind.corruptSession,
             ProfileFailureKind.quality,
             ProfileFailureKind.budget,
             ProfileFailureKind.staleInput,
           }.contains(kind),
       super(messageFor(kind));
  final ProfileGenerationStage stage;
  final ProfileFailureKind kind;
  final String code;
  final bool recoveryAvailable;
  static String messageFor(ProfileFailureKind kind) => switch (kind) {
    ProfileFailureKind.connection => 'The generation connection was interrupted. The saved session can continue from its last completed stage.',
    ProfileFailureKind.timeout => 'The generation stage timed out. Completed images and reviews are saved; resume the session to continue.',
    ProfileFailureKind.authentication => 'The generation account needs attention. Sign in again, then resume the saved session.',
    ProfileFailureKind.usageLimit => 'The generation account limit was reached. Resume the saved session after the limit resets.',
    ProfileFailureKind.invalidResponse => 'The AI response is still invalid after automatic repair. The image and completed stages are saved; resume to retry this stage.',
    ProfileFailureKind.requestRejected => 'The service rejected this generation request. Completed stages are saved. Check the model and request before starting again.',
    ProfileFailureKind.invalidImage => 'The image service returned an unreadable image. Completed session stages are saved.',
    ProfileFailureKind.storage => 'The generation session could not be saved. Check available storage and access, then retry. Approved artwork is unchanged.',
    ProfileFailureKind.corruptSession => 'The saved generation session is damaged. Start a new generation to preserve it separately and retry. Approved artwork is unchanged.',
    ProfileFailureKind.staleInput => 'The scene, references, account or model changed. Start a new generation; the previous session cannot replace the changed artwork.',
    ProfileFailureKind.busy => 'This generation session is already active in another window. Wait for it to finish or stop it there.',
    ProfileFailureKind.budget => 'The saved generation session reached its request limit. Completed work is preserved; start a new generation explicitly to try again.',
    ProfileFailureKind.cancelled => 'Generation stopped. The saved session can continue from its last completed stage.',
    ProfileFailureKind.quality => 'Automatic repair could not resolve all visual differences. The images and review history are saved.',
    ProfileFailureKind.unexpected => 'This generation stage failed unexpectedly. Its diagnostic code and completed session stages are saved.',
  };
  String get stageLabel => profileGenerationStageLabel(stage);

  Map<String, dynamic> toJson() => {
    'stage': stage.name,
    'kind': kind.name,
    'code': code,
    'recoveryAvailable': recoveryAvailable,
  };
  factory ProfileGenerationFailure.fromJson(Map<String, dynamic> j) {
    final stage = ProfileGenerationStage.values
        .where((s) => s.name == j['stage'])
        .firstOrNull;
    final kind = ProfileFailureKind.values
        .where((s) => s.name == j['kind'])
        .firstOrNull;
    if (stage == null ||
        kind == null ||
        j['code'] is! String ||
        (j['code'] as String).length > 160 ||
        !RegExp(r'^[a-zA-Z0-9_.:-]*$').hasMatch(j['code']) ||
        j['recoveryAvailable'] is! bool) {
      throw const FormatException('Invalid generation diagnostic');
    }
    return ProfileGenerationFailure(
      stage,
      kind,
      code: j['code'],
      recoveryAvailable: j['recoveryAvailable'],
    );
  }
}

String profileGenerationStageLabel(ProfileGenerationStage stage) =>
    switch (stage) {
      ProfileGenerationStage.generating => 'Image generation',
      ProfileGenerationStage.validating => 'Checking the generated image',
      ProfileGenerationStage.reviewing => 'Visual review',
      ProfileGenerationStage.replanning => 'Repair planning',
      ProfileGenerationStage.ready => 'Preparing the reviewed image',
      ProfileGenerationStage.completed => 'Saving the image candidate',
    };
