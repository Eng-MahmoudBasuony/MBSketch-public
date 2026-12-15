import 'dart:typed_data';

import '../contracts/scene_linker.dart';
import '../sync_document.dart';
import '../sync_emphasis_options.dart';
import '../sync_link_identity.dart';
import '../sync_link_refinement.dart';
import 'sync_scene_artwork.dart';

/// Session-local semantic links. Timing edits do not change the source image.
final class SyncSceneLinks {
  SyncSceneLinks(this.artwork, this.linker, this.snapshot);

  final SyncSceneArtwork artwork;
  final SceneSpeechLinker linker;
  final Future<Uint8List> Function() snapshot;
  Future<Uint8List>? _image;
  String? _semanticIdentity;
  String? get semanticIdentity => _semanticIdentity;
  (String, String)? _source;
  List<ElementSpeechLink> _cached = const [];

  Future<({List<ElementSpeechLink> links, bool reused})?> resolve({
    required SpeechTranscript transcript,
    required String script,
    required bool Function() active,
  }) async {
    final identity = SyncLinkIdentity(artwork.scene);
    final fingerprint = await identity.fingerprint(
      transcript,
      script,
      artwork.settings,
    );
    if (!active()) return null;
    _semanticIdentity = fingerprint;
    final key = (transcript.fingerprint, script);
    if (_cached.isEmpty) {
      final restored = identity.restore(fingerprint, transcript.words.length);
      if (restored != null) {
        _cached = restored;
        _source = key;
      }
    }
    if (key == _source) return (links: _cached, reused: true);
    if (artwork.coverage == null) {
      await artwork.prepareCoverage(active);
      if (!active()) return null;
    }
    final links = await _request(transcript, script, active);
    if (!active() || links == null) return null;
    _source = key;
    _cached = links;
    return (links: links, reused: false);
  }

  Future<List<ElementSpeechLink>?> refine({
    required SpeechTranscript transcript,
    required String script,
    required bool Function() active,
    required List<SyncCue> feedback,
    required List<ElementSpeechLink> baseline,
    required Set<String> rejected,
  }) async {
    final reviewed = await _request(
      transcript,
      script,
      active,
      feedback: feedback,
      baseline: baseline,
    );
    if (!active() || reviewed == null) return null;
    return _cached = refinePenLinks(baseline, reviewed, rejected);
  }

  Future<List<ElementSpeechLink>?> _request(
    SpeechTranscript transcript,
    String script,
    bool Function() active, {
    List<SyncCue> feedback = const [],
    List<ElementSpeechLink> baseline = const [],
  }) async {
    final pending = _image ??= snapshot();
    final Uint8List image;
    try {
      image = await pending;
    } catch (_) {
      // Concurrent callers can share a capture. Keep any newer retry intact.
      if (identical(_image, pending)) _image = null;
      rethrow;
    }
    if (!active()) return null;
    return linker.link(
      scene: artwork.scene,
      transcript: transcript,
      script: script,
      image: image,
      safeEmphasis: safeSyncEmphasisOptions(
        artwork.scene,
        artwork.settings,
        artwork.coverage,
      ),
      protectedRegionTargets: {
        for (final g in artwork.scene.graphics)
          if (g.visible && !g.locked && artwork.coverage?.masks[g.id] != null)
            g.id,
      },
      rejectedEmphases: feedback,
      baselineLinks: baseline,
    );
  }
}
