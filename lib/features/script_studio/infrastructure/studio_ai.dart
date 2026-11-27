import 'dart:typed_data';

export 'studio_ai_stub.dart' if (dart.library.io) 'studio_ai_io.dart';

class StudioConnection {
  const StudioConnection({
    this.signedIn = false,
    this.models = const [],
    this.model = '',
    this.email = '',
    this.plan = '',
    this.efforts = const {},
    this.defaultEfforts = const {},
    this.limits = '',
  });
  final bool signedIn;
  final List<String> models;
  final String model, limits, email, plan;
  final Map<String, List<String>> efforts;
  final Map<String, String> defaultEfforts;
}

abstract interface class StudioAi {
  Future<StudioConnection> connect();
  Future<void> login();
  Future<void> logout();
  Stream<bool> get accountChanges;
  Future<Map<String, dynamic>> generate({
    required String instructions,
    required String prompt,
    required Map<String, dynamic> schema,
    required String model,
    String effort = '',
  });
  Future<void> cancel();
  Future<void> close();
  int get inputTokens;
  int get outputTokens;
}

/// Optional visual capability, separate from text-only callers and test fakes.
abstract interface class VisualStudioAi {
  Future<Map<String, dynamic>> generateVisual({
    required String instructions,
    required String prompt,
    required Map<String, dynamic> schema,
    required String model,
    required Uint8List image,
  });
}

/// Multiple separately attached style references, with the same effort contract
/// as text generation. Optional so existing providers cannot silently drop them.
abstract interface class ReferenceStudioAi {
  Future<Map<String, dynamic>> generateReferences({
    required String instructions,
    required String prompt,
    required Map<String, dynamic> schema,
    required String model,
    required List<Uint8List> images,
    String effort = '',
  });
}
