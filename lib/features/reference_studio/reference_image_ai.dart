import 'dart:typed_data';

abstract interface class ReferenceImageAi {
  Future<bool> available();
  Future<Uint8List> generate({
    required String model,
    required String prompt,
    required Uint8List reference,
    Uint8List? target,
  });
  Future<List<Map<String, dynamic>>> regions({
    required String model,
    required Uint8List image,
  });
  Future<void> cancel();
  Future<void> close();
}

/// Optional region-only revision. Existing manual layer providers keep their
/// original contract; a supporting provider must not redraw the source image.
abstract interface class ReferenceRegionRevisionAi {
  Future<List<Map<String, dynamic>>> reviseRegions({
    required String model,
    required Uint8List image,
    required String narration,
    required List<String> issues,
    required List<Map<String, dynamic>> previousRegions,
  });
}

enum ReferenceImageFailureCode {
  signInRequired,
  authenticationRejected,
  usageLimit,
  regionTimeout,
  unavailable,
}

class ReferenceImageFailure extends StateError {
  ReferenceImageFailure(this.code) : super(code.name);
  final ReferenceImageFailureCode code;
  String get userMessage => switch (code) {
    ReferenceImageFailureCode.signInRequired => 'Sign in to ChatGPT from Script studio, then retry. Saved artwork is unchanged.',
    ReferenceImageFailureCode.authenticationRejected => 'The image service rejected authentication after reconnecting. You are not signed out. Try again later. Saved artwork is unchanged.',
    ReferenceImageFailureCode.usageLimit => 'The image generation limit was reached. Wait for it to reset. Saved artwork is unchanged.',
    ReferenceImageFailureCode.regionTimeout => 'Detailed element analysis timed out. Saved artwork is unchanged. Retry or select animation regions manually.',
    ReferenceImageFailureCode.unavailable => 'Reference-style image generation is unavailable. No artwork was changed. Choose vector artwork explicitly or retry with image generation available.',
  };
}

/// Optional capability: providers must not silently discard extra references.
abstract interface class MultiReferenceImageAi {
  Future<Uint8List> generateReferences({
    required String model,
    required String prompt,
    required List<Uint8List> references,
    Uint8List? target,
  });
}
