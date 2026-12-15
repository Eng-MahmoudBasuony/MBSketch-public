import 'dart:typed_data';

import '../../../../core/document/domain/project.dart';
import '../sync_document.dart';

abstract interface class SceneSpeechLinker {
  bool get supportsEmphasisReview;
  Future<List<ElementSpeechLink>> link({
    required Scene scene,
    required SpeechTranscript transcript,
    required String script,
    required Uint8List image,
    Map<String, List<SyncEmphasis>> safeEmphasis = const {},
    Set<String> protectedRegionTargets = const {},
    List<SyncCue> rejectedEmphases = const [],
    List<ElementSpeechLink> baselineLinks = const [],
  });
  Future<void> cancel();
}
