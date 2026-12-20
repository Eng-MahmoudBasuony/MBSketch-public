import 'dart:async';
import 'dart:typed_data';

import '../../../core/generation/contracts/studio_ai.dart';
import '../domain/drawing_style.dart';

Future<Map<String, dynamic>> runVisualRequest(
  Future<StudioAi> Function() open,
  bool Function() current, {
  required String instructions,
  required String prompt,
  required Uint8List image,
  required Map<String, dynamic> schema,
}) async {
  void check() {
    if (!current()) throw const EditFailure('STALE_CONTEXT');
  }

  check();
  final ai = await open();
  Timer? monitor;
  try {
    check();
    monitor = Timer.periodic(const Duration(milliseconds: 300), (timer) {
      if (!current()) {
        timer.cancel();
        unawaited(ai.cancel());
      }
    });
    final connection = await ai.connect().timeout(const Duration(seconds: 12));
    check();
    if (!connection.signedIn ||
        connection.model.isEmpty ||
        ai is! VisualStudioAi) {
      throw const EditFailure('VISUAL_STUDIO_REQUIRED');
    }
    final reply = await (ai as VisualStudioAi)
        .generateVisual(
          instructions: instructions,
          prompt: prompt,
          image: image,
          model: connection.model,
          schema: schema,
        )
        .timeout(const Duration(seconds: 75));
    check();
    return reply;
  } on EditFailure {
    rethrow;
  } catch (_) {
    check();
    throw const EditFailure('VISUAL_ANALYSIS_FAILED');
  } finally {
    monitor?.cancel();
    await ai.close();
  }
}
