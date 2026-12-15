part of '../director_automatic_production.dart';

typedef _Resume = ({
  String fingerprint,
  String referenceDigest,
  DirectorPreparation? cached,
  bool legacyPending,
});

extension _RestorePreparation on _ProductionAttempt {
  Future<_Resume> _restore() async {
    final spending = this.spending;
    final profile = this.profile;
    final fingerprints = preparations == null
        ? <String, String>{'bound': '', 'legacyReviewed': ''}
        : await compute(directorPreparationFingerprints, {
            'identity': identity,
            if (spending != null)
              'operation': {
                'id': spending.snapshot.record!.operationId,
                'account': spending.snapshot.record!.account,
                'input': spending.snapshot.record!.inputFingerprint,
              },
            'model': model,
            'effort': effort,
            'direction': direction,
            'sourceMaterial': providedSourceMaterial,
            'settings': source.settings.toJson(),
            'sources': track.sources,
            // Prepared artwork/story ownership follows exact recorded content. All
            // spoken times/confidence are recomputed, never restored from this cache.
            'words': track.words.map((w) => w.text).toList(),
            'audio': track.encodedAudioSources,
            'reference': reference.png,
            if (profile != null) 'designProfile': profile.toJson(),
            'unitReviewPolicy': completeTeachingUnitContract,
            'artworkDirection': directorIndependentArtworkDirection,
            'nativeCapabilities':
                production.technical == null || profile != null
                ? null
                : technicalTeachingCapabilities,
          });
    final fingerprint = fingerprints['bound']!;
    check();
    final referenceDigest = directorReferenceDigest(reference.png);
    final stored = await preparations?.read(source.id);
    check();
    final legacy =
        spending != null &&
        stored != null &&
        stored.operationBinding == null &&
        stored.input == fingerprints['legacyReviewed'] &&
        stored.reference == referenceDigest;
    final legacyPending =
        stored != null &&
        stored.input != fingerprint &&
        canRetainBoundLegacyPending(
          stored: stored,
          source: source,
          track: track,
          operationBinding: spending?.preparationBinding,
          referenceDigest: referenceDigest,
        );
    if (stored != null &&
        spending != null &&
        stored.operationBinding == spending.preparationBinding &&
        stored.input != fingerprint &&
        !legacyPending) {
      // Never spend on fresh planning or overwrite paid pending source when a
      // same-operation context cannot be matched or safely migrated.
      throw const StudioGenerationStopped(directorPreparationChanged);
    }
    // A v1 reviewed asset may be retained as SOURCE under an exact legacy
    // input match, but its account-less approval cannot cross the new binding.
    // It enters pending and repeats current separation/content/integrity review.
    final cached = legacy || legacyPending
        ? DirectorPreparation(
            projectId: source.id,
            input: fingerprint,
            reference: referenceDigest,
            operationBinding: spending?.preparationBinding,
            story: stored.story,
            pendingBoards: legacyPending ? stored.pendingBoards : stored.boards,
            classifiedKinds: legacyPending ? stored.classifiedKinds : const {},
            separationRepairs: legacyPending
                ? stored.separationRepairs
                : const {},
          )
        : stored != null &&
              stored.input == fingerprint &&
              stored.reference == referenceDigest &&
              (spending == null ||
                  stored.operationBinding == spending.preparationBinding)
        ? stored
        : null;
    if (cached != null) {
      progress(
        cached.pendingBoards.isEmpty
            ? 'Reusing reviewed scene preparation…'
            : 'Restoring pending preparation for review…',
      );
    }
    return (
      fingerprint: fingerprint,
      referenceDigest: referenceDigest,
      cached: cached,
      legacyPending: legacyPending,
    );
  }
}
