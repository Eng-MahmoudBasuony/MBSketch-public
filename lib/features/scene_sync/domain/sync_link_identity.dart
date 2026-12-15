import 'package:flutter/foundation.dart' show compute;

import '../../../core/document/domain/project.dart';
import 'parse_scene_links.dart';
import 'semantic_fingerprint.dart';
import 'sync_document.dart';

/// The same set of original graphics drives both identity and cache validation.
class SyncLinkIdentity {
  SyncLinkIdentity(this.scene)
    : originals = scene.graphics.where((g) {
        final metadata = g.sourceJson[graphicSyncKey];
        return metadata is! Map || metadata['generated'] != true;
      }).toList()..sort((a, b) => a.id.compareTo(b.id));
  final Scene scene;
  final List<Graphic> originals;

  Future<String> fingerprint(
    SpeechTranscript transcript,
    String script,
    ProjectSettings settings,
  ) => compute(semanticFingerprint, {
    'directionRevision': sceneDirectionRevision,
    'audio': transcript.fingerprint,
    'script': script,
    'settings': settings.toJson(),
    'graphics': [
      for (final g in originals)
        g.toJson()
          ..remove('Delay')
          ..remove('Duration')
          ..remove(graphicSyncKey),
    ],
  });

  List<ElementSpeechLink>? restore(String identity, int wordCount) {
    final saved = scene.sourceJson[sceneSyncKey];
    if (saved is! Map || saved['semanticIdentity'] != identity) return null;
    try {
      return parseSceneLinks(
        {'links': saved['links']},
        originals.where((g) => g.visible).map((g) => g.id).toSet(),
        wordCount,
      );
    } on FormatException {
      // Old or invalid metadata falls back to a fresh semantic analysis.
      return null;
    }
  }
}
