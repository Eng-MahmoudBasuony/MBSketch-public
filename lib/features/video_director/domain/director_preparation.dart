import 'dart:convert';

import '../../design_profiles/domain/profile_visual_contract.dart';

import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import '../../reference_studio/domain/reference_document.dart';
import '../../../core/document/domain/project.dart';
import 'director_storyboard.dart';

const directorPreparationRevision = 2;
// File-format additions do not invalidate unchanged legacy reviewed content.
const directorPreparationIdentityRevision = 1;
const directorPreparationMaxBytes = 128 * 1024 * 1024;
const directorMaxSeparationRepairs = 1;
const directorPreparationSourceIdentityRevision = 2;
const directorPreparationChanged =
    'Saved preparation does not match the current operation context. It was kept. Restore the matching input or start a new operation explicitly.';

String _digest(Object value) =>
    sha256.convert(utf8.encode(jsonEncode(value))).toString();
String directorReferenceDigest(Uint8List bytes) =>
    sha256.convert(bytes).toString();
String directorBoardSourceDigest(ReferenceBoard board) =>
    directorReferenceDigest(base64Decode(board.image!));
String directorBoardRegionsDigest(ReferenceBoard board) => _digest({
  'parts': board.parts.map((p) => p.toJson()).toList(),
  'editableScene': board.editableScene?.toJson(),
  'cutoutSignature': board.cutoutSignature,
});

/// Pure fingerprint work runs on a worker. Original encoded audio is hashed,
/// never rewritten or included in the saved preparation file.
String directorPreparationIdentity(Map<String, Object?> input) => _digest({
  'revision': directorPreparationIdentityRevision,
  ...input,
  if (input['designProfile'] != null)
    'profileVisualPolicy': profileVisualPolicyRevision,
  'audio': [for (final data in input['audio'] as List) _digest(data as String)],
  'reference': directorReferenceDigest(input['reference'] as Uint8List),
});

Map<String, String> directorPreparationFingerprints(
  Map<String, Object?> input,
) {
  final legacy = Map<String, Object?>.of(input)..remove('operation');
  return {
    'bound': directorPreparationIdentity(input),
    'legacyReviewed': directorPreparationIdentity(legacy),
  };
}

/// A bounded checkpoint keeps validated coverage, pending artifacts and
/// reviewed source/regions in distinct collections. Pending is never approval. Timing, cameras and document commits are not
/// cached, so a resumed attempt still uses current shared scheduling/rendering.
class DirectorPreparation {
  DirectorPreparation({
    required this.projectId,
    required this.input,
    required this.reference,
    this.operationBinding,
    this.sourceIdentityRevision = directorPreparationSourceIdentityRevision,
    required Map<String, dynamic> story,
    List<ReferenceBoard> boards = const [],
    List<ReferenceBoard> pendingBoards = const [],
    Map<String, bool> classifiedKinds = const {},
    Map<String, int> separationRepairs = const {},
  }) : story = freezeSource(story),
       boards = List.unmodifiable(boards),
       pendingBoards = List.unmodifiable(pendingBoards),
       classifiedKinds = Map.unmodifiable(classifiedKinds),
       separationRepairs = Map.unmodifiable(separationRepairs);
  final String projectId, input, reference;
  final String? operationBinding;
  final int sourceIdentityRevision;
  final Map<String, dynamic> story;
  final List<ReferenceBoard> boards, pendingBoards;
  final Map<String, bool> classifiedKinds;
  final Map<String, int> separationRepairs;
  DirectorPreparation separationRepairStarted(String id) {
    final count = separationRepairs[id] ?? 0;
    if (count >= directorMaxSeparationRepairs) {
      throw const FormatException('Separation correction limit reached');
    }
    return _copy(repairs: {...separationRepairs, id: count + 1});
  }

  DirectorPreparation classified(String id, bool native) =>
      _copy(kinds: {...classifiedKinds, id: native});
  DirectorPreparation pending(ReferenceBoard board) => _copy(
    pending: [
      for (final old in pendingBoards)
        if (old.id != board.id) old,
      board,
    ],
  );
  DirectorPreparation _copy({
    List<ReferenceBoard>? pending,
    Map<String, bool>? kinds,
    Map<String, int>? repairs,
  }) => DirectorPreparation(
    projectId: projectId,
    input: input,
    reference: reference,
    operationBinding: operationBinding,
    sourceIdentityRevision: sourceIdentityRevision,
    story: story,
    boards: boards,
    pendingBoards: pending ?? pendingBoards,
    classifiedKinds: kinds ?? classifiedKinds,
    separationRepairs: repairs ?? separationRepairs,
  );
  DirectorPreparation reviewed(ReferenceBoard board) => DirectorPreparation(
    projectId: projectId,
    input: input,
    reference: reference,
    operationBinding: operationBinding,
    sourceIdentityRevision: sourceIdentityRevision,
    story: story,
    pendingBoards: pendingBoards.where((b) => b.id != board.id).toList(),
    classifiedKinds: classifiedKinds,
    separationRepairs: separationRepairs,
    boards: [
      for (final b in boards)
        if (b.id != board.id) b,
      board,
    ],
  );
  Map<String, dynamic> toJson() => {
    'revision': directorPreparationRevision,
    'projectId': projectId,
    'input': input,
    'referenceSHA256': reference,
    if (operationBinding != null) 'operationBinding': operationBinding,
    'sourceIdentityRevision': sourceIdentityRevision,
    'story': story,
    'storySHA256': _digest(story),
    'classifiedKinds': classifiedKinds,
    'separationRepairs': separationRepairs,
    'pendingBoards': [
      for (final b in pendingBoards)
        {
          'state': 'pending',
          'sha256': _digest(b.toJson()),
          'board': b.toJson(),
        },
    ],
    'boards': [
      for (final b in boards)
        {
          'sourceSHA256': directorBoardSourceDigest(b),
          'regionsSHA256': directorBoardRegionsDigest(b),
          'board': b.toJson(),
        },
    ],
  };
  factory DirectorPreparation.fromJson(Map<String, dynamic> json) {
    final rows = json['boards'];
    bool digest(dynamic v) =>
        v is String && RegExp(r'^[0-9a-f]{64}$').hasMatch(v);
    final sourceRevision = json['sourceIdentityRevision'] ?? 1;
    if (!{1, directorPreparationRevision}.contains(json['revision']) ||
        json['projectId'] is! String ||
        (json['projectId'] as String).isEmpty ||
        !digest(json['input']) ||
        !digest(json['referenceSHA256']) ||
        (json['operationBinding'] != null &&
            !digest(json['operationBinding'])) ||
        (sourceRevision is! int ||
            !{
              1,
              directorPreparationSourceIdentityRevision,
            }.contains(sourceRevision)) ||
        json['story'] is! Map ||
        _digest(json['story'] as Map) != json['storySHA256'] ||
        rows is! List ||
        rows.length > directorMaxStoryBoards) {
      throw const FormatException('Invalid saved preparation');
    }
    final boards = <ReferenceBoard>[], ids = <String>{};
    for (final row in rows) {
      if (row is! Map || row['board'] is! Map) {
        throw const FormatException('Invalid saved board');
      }
      final board = ReferenceBoard.fromJson(
        Map<String, dynamic>.from(row['board'] as Map),
      );
      if (!ids.add(board.id) ||
          !board.approved ||
          board.image == null ||
          (board.editableScene == null &&
              (board.parts.length < 2 ||
                  board.parts.any((p) => p.svg == null))) ||
          directorBoardSourceDigest(board) != row['sourceSHA256'] ||
          directorBoardRegionsDigest(board) != row['regionsSHA256']) {
        throw const FormatException('Saved preparation fingerprint mismatch');
      }
      boards.add(board);
    }
    final rawPending = json['pendingBoards'] ?? const [];
    final rawKinds = json['classifiedKinds'] ?? const {};
    final rawRepairs = json['separationRepairs'] ?? const {};
    if (rawPending is! List ||
        rawKinds is! Map ||
        rawPending.length + boards.length > directorMaxStoryBoards ||
        rawKinds.length > directorMaxStoryBoards ||
        rawKinds.keys.any((k) => k is! String || k.isEmpty) ||
        rawKinds.values.any((v) => v is! bool) ||
        rawRepairs is! Map ||
        rawRepairs.length > directorMaxStoryBoards ||
        rawRepairs.keys.any((k) => k is! String || k.isEmpty) ||
        rawRepairs.values.any(
          (v) => v is! int || v < 1 || v > directorMaxSeparationRepairs,
        )) {
      throw const FormatException('Invalid pending preparation');
    }
    final pending = <ReferenceBoard>[];
    for (final row in rawPending) {
      if (row is! Map ||
          row['state'] != 'pending' ||
          row['board'] is! Map ||
          _digest(row['board'] as Map) != row['sha256']) {
        throw const FormatException('Invalid pending board');
      }
      final board = ReferenceBoard.fromJson(
        Map<String, dynamic>.from(row['board'] as Map),
      );
      if (!ids.add(board.id) ||
          (board.image == null &&
              board.candidate == null &&
              board.editableScene == null &&
              board.editableCandidate == null)) {
        throw const FormatException('Invalid pending board');
      }
      pending.add(board);
    }
    return DirectorPreparation(
      projectId: json['projectId'],
      input: json['input'],
      reference: json['referenceSHA256'],
      operationBinding: json['operationBinding'] as String?,
      sourceIdentityRevision: (json['sourceIdentityRevision'] as int?) ?? 1,
      story: Map<String, dynamic>.from(json['story'] as Map),
      boards: boards,
      pendingBoards: pending,
      classifiedKinds: Map<String, bool>.from(rawKinds),
      separationRepairs: Map<String, int>.from(rawRepairs),
    );
  }
}

/// A one-time source migration for the old ephemeral legacy voiceover IDs.
/// The transport's exact operation binding already proves the complete original
/// document/audio, selected scenes, style, request, account and model. Accept
/// only complete PENDING source under that binding, with a currently valid
/// storyboard and exact current raw/assigned narration. Never carry approval.
/// New identity revisions and unrelated mismatches use the normal exact gate.
bool canRetainBoundLegacyPending({
  required DirectorPreparation stored,
  required DoodleProject source,
  required DirectorNarrationTrack track,
  required String? operationBinding,
  required String referenceDigest,
}) {
  if (stored.sourceIdentityRevision != 1 ||
      operationBinding == null ||
      stored.operationBinding != operationBinding ||
      stored.projectId != source.id ||
      stored.reference != referenceDigest ||
      stored.boards.isNotEmpty ||
      stored.pendingBoards.isEmpty) {
    return false;
  }
  final scenes = {for (final scene in source.scenes) scene.id: scene};
  if (track.sources.isEmpty ||
      track.sources.any((item) {
        final scene = scenes[item['sceneId']];
        return scene == null ||
            scene.sourceJson['FlutterAudioClips'] != null ||
            scene.sourceJson['FlutterVoiceover'] is! Map ||
            scene.audioClips.length != 1 ||
            item['clipId'] != legacyVoiceoverClipId(scene.id);
      })) {
    return false;
  }
  try {
    final story = DirectorStoryPlan(stored.story, track);
    if (story.boards.length != stored.pendingBoards.length) return false;
    for (final board in stored.pendingBoards) {
      final expected = story.boards.where((b) => b.key == board.id).firstOrNull;
      if (expected == null ||
          board.title != expected.title ||
          board.prompt != expected.prompt ||
          board.sourceScript != track.text ||
          board.narration !=
              [
                for (final visit in story.scenes.where(
                  (s) => s.board == board.id,
                ))
                  story.correctedWords
                      .sublist(visit.first, visit.last + 1)
                      .map((w) => w.text)
                      .join(' '),
              ].join(' ')) {
        return false;
      }
    }
    return true;
  } on FormatException {
    return false;
  } on TypeError {
    return false;
  }
}

abstract interface class DirectorPreparationRepository {
  Future<DirectorPreparation?> read(String projectId);
  Future<void> write(
    String projectId,
    DirectorPreparation preparation, {
    required bool Function() active,
  });
}
