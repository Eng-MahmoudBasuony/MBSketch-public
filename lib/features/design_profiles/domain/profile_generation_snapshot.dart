import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'profile_generation_failure.dart';
import 'profile_visual_review.dart';

const profileGenerationSnapshotVersion = 1;
const profileGenerationImageByteLimit = 40000000;
const profileGenerationSnapshotByteLimit = 110000000;
const profileGenerationPromptLimit = 128000;
const profileGenerationTextAttempts = 3;
const profileGenerationTextRequestLimit =
    (profileCorrectionLimit + 2) * profileGenerationTextAttempts;
const profileGenerationImageRetries = 1;
const profileGenerationHistoryLimit = profileCorrectionLimit + 1;

String profileGenerationDigest(List<int> bytes) =>
    sha256.convert(bytes).toString();
bool profileGenerationHash(Object? value) =>
    value is String && RegExp(r'^[0-9a-f]{64}$').hasMatch(value);

/// Durable inference draft, separate from the project and its Undo history.
/// The next stage, reservations and completed pixels survive process restarts.
class ProfileGenerationSnapshot {
  ProfileGenerationSnapshot({
    required this.runId,
    required this.inputKey,
    required this.sourceKey,
    required this.prompt,
    required this.model,
    required this.effort,
    this.intent = '',
    this.accountKey,
    this.requiresReview = true,
    this.revision = 0,
    this.stage = ProfileGenerationStage.generating,
    this.imagesRequested = 0,
    this.imagesCompleted = 0,
    this.inFlight = false,
    Uint8List? candidate,
    Uint8List? bestCandidate,
    Map<String, dynamic>? review,
    Map<String, dynamic>? bestReview,
    Map<String, dynamic>? repairPlan,
    Map<String, dynamic>? repairReview,
    List<Map<String, dynamic>> history = const [],
    Map<String, int> textAttempts = const {},
    this.failure,
  }) : candidate = candidate?.asUnmodifiableView(),
       bestCandidate = bestCandidate?.asUnmodifiableView(),
       _review = review == null ? null : jsonEncode(review),
       _bestReview = bestReview == null ? null : jsonEncode(bestReview),
       _repairPlan = repairPlan == null ? null : jsonEncode(repairPlan),
       _repairReview = repairReview == null ? null : jsonEncode(repairReview),
       _history = jsonEncode(history),
       textAttempts = Map.unmodifiable(textAttempts);
  final String runId, inputKey, sourceKey, prompt, model, effort, intent;
  final String? accountKey;
  final int revision, imagesRequested, imagesCompleted;
  final ProfileGenerationStage stage;
  final bool inFlight, requiresReview;
  final Uint8List? candidate, bestCandidate;
  final String? _review, _bestReview, _repairPlan, _repairReview;
  final String _history;
  final Map<String, int> textAttempts;
  final ProfileGenerationFailure? failure;
  Map<String, dynamic>? get review => _review == null
      ? null
      : Map<String, dynamic>.from(jsonDecode(_review) as Map);
  Map<String, dynamic>? get bestReview => _bestReview == null
      ? null
      : Map<String, dynamic>.from(jsonDecode(_bestReview) as Map);
  Map<String, dynamic>? get repairPlan => _repairPlan == null
      ? null
      : Map<String, dynamic>.from(jsonDecode(_repairPlan) as Map);
  Map<String, dynamic>? get repairReview => _repairReview == null
      ? null
      : Map<String, dynamic>.from(jsonDecode(_repairReview) as Map);
  List<Map<String, dynamic>> get history => (jsonDecode(_history) as List)
      .map((v) => Map<String, dynamic>.from(v as Map))
      .toList();
  ProfileGenerationSnapshot copyWith({
    String? accountKey,
    int? revision,
    ProfileGenerationStage? stage,
    int? imagesRequested,
    int? imagesCompleted,
    bool? inFlight,
    Uint8List? candidate,
    Uint8List? bestCandidate,
    Map<String, dynamic>? review,
    bool clearReview = false,
    Map<String, dynamic>? bestReview,
    Map<String, dynamic>? repairPlan,
    Map<String, dynamic>? repairReview,
    List<Map<String, dynamic>>? history,
    Map<String, int>? textAttempts,
    ProfileGenerationFailure? failure,
    bool clearFailure = false,
  }) => ProfileGenerationSnapshot(
    runId: runId,
    inputKey: inputKey,
    sourceKey: sourceKey,
    prompt: prompt,
    model: model,
    effort: effort,
    intent: intent,
    accountKey: accountKey ?? this.accountKey,
    requiresReview: requiresReview,
    revision: revision ?? this.revision,
    stage: stage ?? this.stage,
    imagesRequested: imagesRequested ?? this.imagesRequested,
    imagesCompleted: imagesCompleted ?? this.imagesCompleted,
    inFlight: inFlight ?? this.inFlight,
    candidate: candidate ?? this.candidate,
    bestCandidate: bestCandidate ?? this.bestCandidate,
    review: clearReview ? null : review ?? this.review,
    bestReview: bestReview ?? this.bestReview,
    repairPlan: repairPlan ?? this.repairPlan,
    repairReview: repairReview ?? this.repairReview,
    history: history ?? this.history,
    textAttempts: textAttempts ?? this.textAttempts,
    failure: clearFailure ? null : failure ?? this.failure,
  );
  Map<String, dynamic> toJson({bool inlineImages = true}) => {
    'version': profileGenerationSnapshotVersion,
    'runId': runId,
    'inputKey': inputKey,
    'sourceKey': sourceKey,
    'prompt': prompt,
    'model': model,
    'effort': effort,
    'intent': intent,
    'accountKey': accountKey,
    'requiresReview': requiresReview,
    'revision': revision,
    'stage': stage.name,
    'imagesRequested': imagesRequested,
    'imagesCompleted': imagesCompleted,
    'inFlight': inFlight,
    if (candidate != null) 'candidate': _image(candidate!, inlineImages),
    if (bestCandidate != null && !identical(candidate, bestCandidate))
      'bestCandidate': _image(bestCandidate!, inlineImages),
    if (bestCandidate != null && identical(candidate, bestCandidate))
      'bestIsCandidate': true,
    'review': review,
    'bestReview': bestReview,
    'repairPlan': repairPlan,
    'repairReview': repairReview,
    'history': history,
    'textAttempts': textAttempts,
    'failure': failure?.toJson(),
  };
  static Map<String, dynamic> _image(Uint8List bytes, bool inlineImages) => {
    'sha256': profileGenerationDigest(bytes),
    if (inlineImages) 'png': base64Encode(bytes),
  };
  factory ProfileGenerationSnapshot.fromJson(
    Map<String, dynamic> j, {
    Map<String, Uint8List> images = const {},
  }) {
    Never invalid() =>
        throw const FormatException('Invalid generation checkpoint');
    if (j['version'] != profileGenerationSnapshotVersion ||
        !profileGenerationHash(j['runId']) ||
        (j['accountKey'] != null && !profileGenerationHash(j['accountKey'])) ||
        !profileGenerationHash(j['inputKey']) ||
        !profileGenerationHash(j['sourceKey']) ||
        j['prompt'] is! String ||
        (j['prompt'] as String).length > profileGenerationPromptLimit ||
        j['model'] is! String ||
        (j['model'] as String).isEmpty ||
        (j['model'] as String).length > 200 ||
        j['effort'] is! String ||
        (j['effort'] as String).length > 40 ||
        j['intent'] is! String ||
        (j['intent'] as String).length > profileGenerationPromptLimit ||
        j['revision'] is! int ||
        j['revision'] < 0 ||
        j['imagesRequested'] is! int ||
        j['imagesRequested'] < 0 ||
        j['imagesRequested'] > profileGenerationHistoryLimit ||
        j['imagesCompleted'] is! int ||
        j['imagesCompleted'] < 0 ||
        j['imagesCompleted'] > j['imagesRequested'] ||
        j['inFlight'] is! bool ||
        j['requiresReview'] is! bool) {
      invalid();
    }
    final stage = ProfileGenerationStage.values
        .where((s) => s.name == j['stage'])
        .firstOrNull;
    if (stage == null) invalid();
    Uint8List? image(dynamic v) {
      if (v == null) return null;
      if (v is! Map ||
          (v['png'] is! String && images[v['sha256']] == null) ||
          !profileGenerationHash(v['sha256']) ||
          (v['png'] is String ? (v['png'] as String).length : 0) >
              (profileGenerationImageByteLimit * 4 / 3).ceil() + 8) {
        invalid();
      }
      final b = images[v['sha256']] ?? base64Decode(v['png']);
      if (b.length > profileGenerationImageByteLimit ||
          profileGenerationDigest(b) != v['sha256']) {
        invalid();
      }
      return b;
    }

    final candidate = image(j['candidate']),
        best = j['bestIsCandidate'] == true
            ? candidate
            : image(j['bestCandidate']);
    final history = j['history'], attempts = j['textAttempts'];
    if (history is! List ||
        history.length > profileGenerationHistoryLimit ||
        attempts is! Map ||
        attempts.length > profileGenerationHistoryLimit + 1) {
      invalid();
    }
    final counts = <String, int>{};
    for (final e in attempts.entries) {
      if (e.key is! String ||
          !RegExp(r'^(review|replan):[1-6]$').hasMatch(e.key) ||
          e.value is! int ||
          e.value < 0 ||
          e.value > profileGenerationTextRequestLimit) {
        invalid();
      }
      counts[e.key] = e.value;
    }
    if (counts.values.fold<int>(0, (a, b) => a + b) >
        profileGenerationTextRequestLimit) {
      invalid();
    }
    final histories = <Map<String, dynamic>>[];
    for (final h in history) {
      if (h is! Map ||
          h['attempt'] is! int ||
          h['attempt'] < 1 ||
          h['attempt'] > profileGenerationHistoryLimit ||
          h['review'] is! Map) {
        invalid();
      }
      histories.add(Map<String, dynamic>.from(h));
    }
    Map<String, dynamic>? map(dynamic v) {
      if (v == null) return null;
      if (v is! Map) invalid();
      return Map<String, dynamic>.from(v);
    }

    final review = map(j['review']),
        bestReview = map(j['bestReview']),
        plan = map(j['repairPlan']),
        repairReview = map(j['repairReview']);
    if ((plan != null && repairReview == null) ||
        (stage == ProfileGenerationStage.reviewing &&
            j['imagesCompleted'] < 1) ||
        (stage != ProfileGenerationStage.generating && candidate == null) ||
        (best != null && bestReview == null) ||
        (bestReview != null && best == null) ||
        (stage == ProfileGenerationStage.replanning && bestReview == null) ||
        ((stage == ProfileGenerationStage.ready ||
                stage == ProfileGenerationStage.completed) &&
            review == null &&
            j['requiresReview'] == true)) {
      invalid();
    }
    return ProfileGenerationSnapshot(
      runId: j['runId'],
      inputKey: j['inputKey'],
      sourceKey: j['sourceKey'],
      prompt: j['prompt'],
      model: j['model'],
      effort: j['effort'],
      intent: j['intent'],
      accountKey: j['accountKey'],
      requiresReview: j['requiresReview'],
      revision: j['revision'],
      stage: stage,
      imagesRequested: j['imagesRequested'],
      imagesCompleted: j['imagesCompleted'],
      inFlight: j['inFlight'],
      candidate: candidate,
      bestCandidate: best,
      review: review,
      bestReview: bestReview,
      repairPlan: plan,
      repairReview: repairReview,
      history: histories,
      textAttempts: counts,
      failure: j['failure'] == null
          ? null
          : ProfileGenerationFailure.fromJson(map(j['failure'])!),
    );
  }
}

abstract interface class ProfileGenerationSessionRepository {
  Future<ProfileGenerationSessionLease> open(String scope);
  Future<ProfileGenerationSessionInfo?> describe(String scope);
}

/// The opener owns this lease and releases it in finally. OS locks are released
/// after a crash, so a reopened app can resume immediately without a time lease.
abstract interface class ProfileGenerationSessionLease {
  Future<ProfileGenerationSnapshot?> read();
  Future<void> write(ProfileGenerationSnapshot snapshot);
  Future<void> archive();
  Future<void> close();
}

/// Small UI metadata. Opening a studio never decodes checkpoint image blobs.
class ProfileGenerationSessionInfo {
  const ProfileGenerationSessionInfo({
    required this.sourceKey,
    required this.intent,
    this.model = '',
    required this.stage,
    required this.imagesRequested,
    required this.imagesCompleted,
    required this.textRequests,
    this.candidateHash,
    this.failure,
  });
  final String sourceKey, intent, model;
  final ProfileGenerationStage stage;
  final int imagesRequested, imagesCompleted, textRequests;
  final String? candidateHash;
  final ProfileGenerationFailure? failure;
  factory ProfileGenerationSessionInfo.fromJson(Map<String, dynamic> j) {
    final stage = ProfileGenerationStage.values
        .where((s) => s.name == j['stage'])
        .firstOrNull;
    if (j['version'] != profileGenerationSnapshotVersion ||
        stage == null ||
        !profileGenerationHash(j['sourceKey']) ||
        j['intent'] is! String ||
        (j['intent'] as String).length > profileGenerationPromptLimit ||
        j['imagesRequested'] is! int ||
        j['imagesRequested'] < 0 ||
        j['imagesRequested'] > profileGenerationHistoryLimit ||
        j['imagesCompleted'] is! int ||
        j['imagesCompleted'] < 0 ||
        j['imagesCompleted'] > j['imagesRequested'] ||
        j['textAttempts'] is! Map) {
      throw const FormatException('Invalid session metadata');
    }
    var turns = 0;
    for (final n in (j['textAttempts'] as Map).values) {
      if (n is! int || n < 0 || n > profileGenerationTextRequestLimit) {
        throw const FormatException('Invalid session metadata');
      }
      turns += n;
    }
    if (turns > profileGenerationTextRequestLimit) {
      throw const FormatException('Invalid session metadata');
    }
    return ProfileGenerationSessionInfo(
      sourceKey: j['sourceKey'],
      intent: j['intent'],
      model: j['model'] is String ? j['model'] : '',
      stage: stage,
      imagesRequested: j['imagesRequested'],
      imagesCompleted: j['imagesCompleted'],
      textRequests: turns,
      candidateHash: j['candidate'] is Map ? j['candidate']['sha256'] : null,
      failure: j['failure'] is Map
          ? ProfileGenerationFailure.fromJson(
              Map<String, dynamic>.from(j['failure']),
            )
          : null,
    );
  }
}
