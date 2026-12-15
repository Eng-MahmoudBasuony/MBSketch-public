import 'dart:async';

import '../../../../core/generation/contracts/codex_failure.dart';
import '../../../../core/generation/contracts/reference_image_ai.dart';
import '../../../../core/generation/contracts/studio_generation_stopped.dart';
import '../profile_generation_failure.dart';

ProfileGenerationFailure profileGenerationFailure(
  Object error,
  ProfileGenerationStage stage,
) {
  if (error is ProfileGenerationFailure) return error;
  if (error is TimeoutException) {
    return ProfileGenerationFailure(
      stage,
      ProfileFailureKind.timeout,
      code: 'response_timeout',
    );
  }
  if (error is CodexFailure) {
    final kind = switch (error.code) {
      'timeout' => ProfileFailureKind.timeout,
      'connectionLost' ||
      'serverUnavailable' ||
      'limitsUnknown' => ProfileFailureKind.connection,
      'authenticationRejected' ||
      'chatgptRequired' => ProfileFailureKind.authentication,
      'limitReached' => ProfileFailureKind.usageLimit,
      'cancelled' => ProfileFailureKind.cancelled,
      'invalidRequest' || 'unavailable' => ProfileFailureKind.requestRejected,
      _ => ProfileFailureKind.unexpected,
    };
    return ProfileGenerationFailure(stage, kind, code: error.code);
  }
  if (error is ReferenceImageFailure) {
    final kind = switch (error.code) {
      ReferenceImageFailureCode.signInRequired ||
      ReferenceImageFailureCode.authenticationRejected =>
        ProfileFailureKind.authentication,
      ReferenceImageFailureCode.usageLimit => ProfileFailureKind.usageLimit,
      ReferenceImageFailureCode.regionTimeout => ProfileFailureKind.timeout,
      ReferenceImageFailureCode.unavailable => ProfileFailureKind.connection,
    };
    return ProfileGenerationFailure(stage, kind, code: error.code.name);
  }
  if (error is StudioGenerationStopped) {
    return ProfileGenerationFailure(
      stage,
      ProfileFailureKind.budget,
      code: 'operation_barrier',
    );
  }
  if (error is FormatException) {
    return ProfileGenerationFailure(
      stage,
      stage == ProfileGenerationStage.generating
          ? ProfileFailureKind.invalidImage
          : ProfileFailureKind.invalidResponse,
      code: 'response_invalid',
    );
  }
  if (error is StateError && error.message == 'Image connection lost') {
    return ProfileGenerationFailure(
      stage,
      ProfileFailureKind.connection,
      code: 'connectionLost',
    );
  }
  return ProfileGenerationFailure(
    stage,
    ProfileFailureKind.unexpected,
    code: 'stage_failed',
  );
}

bool profileMayRecoverAutomatically(ProfileGenerationFailure error) =>
    error.kind == ProfileFailureKind.connection ||
    error.kind == ProfileFailureKind.timeout ||
    error.kind == ProfileFailureKind.invalidResponse ||
    error.kind == ProfileFailureKind.invalidImage;
