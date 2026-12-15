import 'dart:convert';

import 'package:flutter/foundation.dart' show compute;

import '../../../../core/document/domain/graphic_connections.dart';
import '../../../../core/document/domain/project.dart';
import '../../../../core/document/domain/scene_audio_rules.dart';
import '../../../../core/generation/contracts/studio_generation_stopped.dart';
import '../../../design_profiles/domain/design_profile.dart';
import '../../../reference_studio/domain/reference_document.dart';
import '../../../reference_studio/domain/reference_production.dart';
import '../../../reference_studio/domain/reference_region_policy.dart';
import '../../../reference_studio/domain/reviews/illustration_review.dart';
import '../../../scene_sync/domain/sync_scheduler.dart';
import '../../../technical_studio/domain/technical_board.dart';
import '../director_example_qualification.dart';
import '../director_preparation.dart';
import '../director_protocol.dart';
import '../director_recording.dart';
import '../director_reference.dart';
import '../director_spend_estimate.dart';
import '../director_storyboard.dart';
import '../reviews/director_attention_review.dart';
import '../reviews/director_board_integrity.dart';
import '../reviews/director_example_qualification.dart';
import '../reviews/director_separation_review.dart';
import '../use_cases/director_spend_operation.dart';
import 'director_board_correction.dart';
import 'director_illustrated_connections.dart';
import 'director_story_planner.dart';

part 'automatic/restore_preparation.dart';
part 'automatic/prepare_boards.dart';
part 'automatic/review_boards.dart';
part 'automatic/assemble_visits.dart';

// Bound correction per board in this attempt; the durable transport ledger
// bounds total spending across attempts. Never retry an entire video.
const directorMaxAutomaticBoardCorrections = 1;
const directorMaxAutomaticExampleQualifications = 1;

typedef DirectorStorySynchronize =
    Future<({Scene scene, List<Map<String, Object?>> notes})> Function(
      Scene scene,
      DirectorStoryAudio audio,
    );

class DirectorAutomaticResult {
  const DirectorAutomaticResult(
    this.scenes,
    this.notes, {
    this.reusedStoryboard = false,
    this.reusedBoardIds = const {},
    this.reusedPendingBoardIds = const {},
  });
  final List<Scene> scenes;
  final List<Map<String, Object?>> notes;
  final bool reusedStoryboard;
  final Set<String> reusedBoardIds, reusedPendingBoardIds;
}

/// Owns an uncommitted production attempt. Shared studio preparation and scene
/// synchronization own artwork/timing; the document host owns the single commit.
class DirectorAutomaticProduction {
  const DirectorAutomaticProduction(
    this.planner,
    this.production,
    this.integrity,
    this.attention,
  );
  final DirectorStoryPlanner planner;
  final ReferenceProduction production;
  final DirectorBoardIntegrity integrity;
  final DirectorAttentionReview attention;

  Future<DirectorAutomaticResult> run({
    required DoodleProject source,
    required DirectorNarrationTrack track,
    required DirectorReference reference,
    required String direction,
    required String model,
    required String effort,
    required String backup,
    required String identity,
    required bool Function() active,
    required void Function(String) progress,
    required DirectorStorySynchronize synchronize,
    String providedSourceMaterial = '',
    DesignProfile? profile,
    DirectorPreparationRepository? preparations,
    DirectorSpendOperation? spending,
  }) => _ProductionAttempt(
    services: this,
    source: source,
    track: track,
    reference: reference,
    direction: direction,
    model: model,
    effort: effort,
    backup: backup,
    identity: identity,
    active: active,
    progress: progress,
    synchronize: synchronize,
    providedSourceMaterial: providedSourceMaterial,
    profile: profile,
    preparations: preparations,
    spending: spending,
  ).run();
}

/// One attempt owns all mutable checkpoint state. A second invocation cannot
/// overwrite the in-flight attempt's pending or reviewed board collection.
final class _ProductionAttempt {
  _ProductionAttempt({
    required this.services,
    required this.source,
    required this.track,
    required this.reference,
    required this.direction,
    required this.model,
    required this.effort,
    required this.backup,
    required this.identity,
    required this.active,
    required this.progress,
    required this.synchronize,
    required this.providedSourceMaterial,
    required this.profile,
    required this.preparations,
    required this.spending,
  });
  final DirectorAutomaticProduction services;
  final DoodleProject source;
  final DirectorNarrationTrack track;
  final DirectorReference reference;
  final String direction;
  final String model;
  final String effort;
  final String backup;
  final String identity;
  final bool Function() active;
  final void Function(String) progress;
  final DirectorStorySynchronize synchronize;
  final String providedSourceMaterial;
  final DesignProfile? profile;
  final DirectorPreparationRepository? preparations;
  final DirectorSpendOperation? spending;

  DirectorStoryPlanner get planner => services.planner;
  ReferenceProduction get production => services.production;
  DirectorBoardIntegrity get integrity => services.integrity;
  DirectorAttentionReview get attention => services.attention;
  late DirectorPreparation checkpoint;
  void check() {
    if (!active()) throw const FormatException('stale_project');
  }

  Future<void> _savePending() async {
    final preparations = this.preparations;
    if (preparations != null) {
      try {
        await preparations.write(source.id, checkpoint, active: active);
      } catch (_) {
        // Legacy hosts treated optional checkpoints as best effort. A guarded
        // resumable operation instead fails closed before further spending.
        if (spending != null) rethrow;
      }
    }
    check();
  }

  Future<DirectorAutomaticResult> run() async {
    check();
    final resume = await _restore();
    check();
    final cached = resume.cached;
    progress('Planning connected scenes from the recording…');
    final story = await planner.plan(
      track,
      model: model,
      effort: effort,
      direction: '$direction\n$directorIndependentArtworkDirection',
      active: active,
      nativeCapabilities: production.technical == null || profile != null
          ? null
          : technicalTeachingCapabilities,
      preparedPlan: cached?.story,
      profile: profile,
    );
    check();

    final prepared = await _prepareBoards(story, resume);
    check();
    final narrationGroup = newId();
    final notes = <Map<String, Object?>>[];
    if (resume.legacyPending) {
      notes.add({
        'pendingLegacyVoiceoverMigration': true,
        'transferredApprovals': false,
      });
    }

    final (:boardScenes, :reusedIds) = await _reviewBoards(
      story,
      prepared,
      notes,
    );
    check();
    final scenes = await _assembleVisits(
      story,
      boardScenes,
      narrationGroup,
      notes,
    );
    check();
    return DirectorAutomaticResult(
      List.unmodifiable(scenes),
      List.unmodifiable(notes),
      reusedStoryboard:
          cached != null &&
          jsonEncode(story.proposal) == jsonEncode(cached.story),
      reusedBoardIds: Set.unmodifiable(reusedIds),
      reusedPendingBoardIds: prepared.reusedPendingBoardIds,
    );
  }
}
