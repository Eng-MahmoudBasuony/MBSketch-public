import '../../../core/generation/contracts/studio_generation_stopped.dart';

import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Conservative starting ceilings for a short operation, not an estimate of
/// what every recording costs. The UI owns explicit changes to these limits.
const directorDefaultTextTurns = 20;
const directorDefaultImageTurns = 5;
// Storage-validation limits for a bounded journal (not recommended usage or a
// monetary/token cap). Operational defaults and explicit user limits are lower.
const directorMaximumTextTurns = 2000;
const directorMaximumImageTurns = 200;
const directorSpendStopped =
    'Generation stopped at the operation budget. Reserved requests remain counted, including cancelled or uncertain requests.';
const directorSpendTooSmall =
    'The current scene plan cannot finish within the remaining operation budget. Planning requests are already counted. No new request was sent at this checkpoint.';
const directorSpendUnavailable =
    'The operation budget could not be verified. No new generation request was sent.';
const directorSpendIdentityChanged =
    'The account, model or operation input changed. Start a new operation explicitly before continuing; previous requests remain counted.';

const directorSpendMessages = {
  directorSpendStopped,
  directorSpendTooSmall,
  directorSpendUnavailable,
  directorSpendIdentityChanged,
};

enum DirectorSpendKind { text, image }

enum DirectorSpendOutcome { reserved, accepted, uncertain }

class DirectorSpendLimits {
  DirectorSpendLimits({
    this.text = directorDefaultTextTurns,
    this.images = directorDefaultImageTurns,
  }) {
    if (text < 1 ||
        text > directorMaximumTextTurns ||
        images < 0 ||
        images > directorMaximumImageTurns) {
      throw const StudioGenerationStopped(directorSpendUnavailable);
    }
  }
  factory DirectorSpendLimits.fromNumbers(double text, double images) {
    if (!text.isFinite ||
        !images.isFinite ||
        text != text.truncateToDouble() ||
        images != images.truncateToDouble()) {
      throw const FormatException('Enter valid whole request limits.');
    }
    return DirectorSpendLimits(text: text.toInt(), images: images.toInt());
  }
  final int text, images;
  int forKind(DirectorSpendKind kind) =>
      kind == DirectorSpendKind.text ? text : images;
  Map<String, dynamic> toJson() => {'text': text, 'images': images};
  factory DirectorSpendLimits.fromJson(Map<String, dynamic> json) {
    if (json['text'] is! int || json['images'] is! int) {
      throw const StudioGenerationStopped(directorSpendUnavailable);
    }
    return DirectorSpendLimits(text: json['text'], images: json['images']);
  }
}

class DirectorSpendReservation {
  const DirectorSpendReservation(this.id, this.kind, this.outcome);
  final String id;
  final DirectorSpendKind kind;
  final DirectorSpendOutcome outcome;
  Map<String, dynamic> toJson() => {
    'id': id,
    'kind': kind.name,
    'outcome': outcome.name,
  };
  factory DirectorSpendReservation.fromJson(Map<String, dynamic> json) {
    final kind = DirectorSpendKind.values
        .where((k) => k.name == json['kind'])
        .firstOrNull;
    final outcome = DirectorSpendOutcome.values
        .where((k) => k.name == json['outcome'])
        .firstOrNull;
    if (json['id'] is! String ||
        (json['id'] as String).isEmpty ||
        kind == null ||
        outcome == null) {
      throw const StudioGenerationStopped(directorSpendUnavailable);
    }
    return DirectorSpendReservation(json['id'], kind, outcome);
  }
}

bool directorSpendDigest(String value) =>
    RegExp(r'^[0-9a-f]{64}$').hasMatch(value);

class DirectorSpendRecord {
  DirectorSpendRecord({
    required this.identity,
    required this.account,
    required this.model,
    required this.limits,
    String? inputFingerprint,
    String? operationId,
    this.minimumTextRemaining = 0,
    this.minimumImagesRemaining = 0,
    List<DirectorSpendReservation> reservations = const [],
  }) : inputFingerprint = inputFingerprint ?? identity,
       operationId = operationId ?? identity,
       reservations = List.unmodifiable(reservations) {
    if (minimumTextRemaining < 0 ||
        minimumImagesRemaining < 0 ||
        !directorSpendDigest(this.inputFingerprint) ||
        !RegExp(r'^[a-zA-Z0-9-]{1,100}$').hasMatch(this.operationId) ||
        !directorSpendDigest(identity) ||
        !directorSpendDigest(account) ||
        model.trim().isEmpty ||
        reservations.map((r) => r.id).toSet().length != reservations.length ||
        used(DirectorSpendKind.text) > limits.text ||
        used(DirectorSpendKind.image) > limits.images) {
      throw const StudioGenerationStopped(directorSpendUnavailable);
    }
  }
  final String identity, account, model, inputFingerprint, operationId;
  final DirectorSpendLimits limits;
  final int minimumTextRemaining, minimumImagesRemaining;
  bool get completionBlocked =>
      remaining(DirectorSpendKind.text) < minimumTextRemaining ||
      remaining(DirectorSpendKind.image) < minimumImagesRemaining;
  DirectorSpendRecord constrained({
    DirectorSpendLimits? limits,
    int? text,
    int? images,
  }) => DirectorSpendRecord(
    identity: identity,
    account: account,
    model: model,
    limits: limits ?? this.limits,
    inputFingerprint: inputFingerprint,
    operationId: operationId,
    reservations: reservations,
    minimumTextRemaining: text ?? minimumTextRemaining,
    minimumImagesRemaining: images ?? minimumImagesRemaining,
  );
  final List<DirectorSpendReservation> reservations;
  int used(DirectorSpendKind kind) =>
      reservations.where((r) => r.kind == kind).length;
  int remaining(DirectorSpendKind kind) => limits.forKind(kind) - used(kind);
  DirectorSpendRecord reserve(String id, DirectorSpendKind kind) {
    if (completionBlocked) {
      throw const StudioGenerationStopped(directorSpendTooSmall);
    }
    if (remaining(kind) <= 0) {
      throw const StudioGenerationStopped(directorSpendStopped);
    }
    if (reservations.any((r) => r.id == id)) {
      throw const StudioGenerationStopped(directorSpendUnavailable);
    }
    return DirectorSpendRecord(
      identity: identity,
      account: account,
      model: model,
      limits: limits,
      inputFingerprint: inputFingerprint,
      operationId: operationId,
      minimumTextRemaining: minimumTextRemaining,
      minimumImagesRemaining: minimumImagesRemaining,
      reservations: [
        ...reservations,
        DirectorSpendReservation(id, kind, DirectorSpendOutcome.reserved),
      ],
    );
  }

  DirectorSpendRecord settle(String id, DirectorSpendOutcome outcome) {
    if (outcome == DirectorSpendOutcome.reserved ||
        !reservations.any((r) => r.id == id)) {
      throw const StudioGenerationStopped(directorSpendUnavailable);
    }
    return DirectorSpendRecord(
      identity: identity,
      account: account,
      model: model,
      limits: limits,
      inputFingerprint: inputFingerprint,
      operationId: operationId,
      minimumTextRemaining: minimumTextRemaining,
      minimumImagesRemaining: minimumImagesRemaining,
      reservations: [
        for (final r in reservations)
          r.id == id ? DirectorSpendReservation(r.id, r.kind, outcome) : r,
      ],
    );
  }

  Map<String, dynamic> toJson() => {
    'revision': 1,
    'identity': identity,
    'input': inputFingerprint,
    'operationId': operationId,
    'account': account,
    'model': model,
    'limits': limits.toJson(),
    'minimumTextRemaining': minimumTextRemaining,
    'minimumImagesRemaining': minimumImagesRemaining,
    'reservations': reservations.map((r) => r.toJson()).toList(),
  };
  factory DirectorSpendRecord.fromJson(Map<String, dynamic> json) {
    if (json['revision'] != 1 ||
        json['identity'] is! String ||
        json['account'] is! String ||
        json['model'] is! String ||
        json['input'] is! String ||
        json['operationId'] is! String ||
        json['minimumTextRemaining'] is! int ||
        json['minimumImagesRemaining'] is! int ||
        json['limits'] is! Map ||
        json['reservations'] is! List ||
        (json['reservations'] as List).length >
            directorMaximumTextTurns + directorMaximumImageTurns) {
      throw const StudioGenerationStopped(directorSpendUnavailable);
    }
    return DirectorSpendRecord(
      identity: json['identity'],
      account: json['account'],
      model: json['model'],
      inputFingerprint: json['input'],
      operationId: json['operationId'],
      minimumTextRemaining: json['minimumTextRemaining'],
      minimumImagesRemaining: json['minimumImagesRemaining'],
      limits: DirectorSpendLimits.fromJson(
        Map<String, dynamic>.from(json['limits']),
      ),
      reservations: [
        for (final r in json['reservations'])
          DirectorSpendReservation.fromJson(
            Map<String, dynamic>.from(r as Map),
          ),
      ],
    );
  }
}

/// Atomic read/validate/write, shared across clients and process restarts.
/// The callback is pure and never dispatches network or document operations.
abstract interface class DirectorSpendRepository {
  Future<DirectorSpendRecord?> read(String identity);
  Future<DirectorSpendRecord> transact(
    String identity,
    DirectorSpendRecord Function(DirectorSpendRecord? current) change,
  );
}

class _DigestSink implements Sink<Digest> {
  Digest? value;
  @override
  void add(Digest data) => value = data;
  @override
  void close() {}
}

/// Streaming avoids a second complete encoded project/audio string. Call from
/// a worker for large operation inputs; no credentials enter this fingerprint.
String directorSpendFingerprint(Map<String, Object?> input) {
  final sink = _DigestSink();
  final encoder = JsonUtf8Encoder().startChunkedConversion(
    sha256.startChunkedConversion(sink),
  );
  encoder.add(input);
  encoder.close();
  return sink.value.toString();
}

String directorSpendAccount(Map<String, dynamic> account) {
  if (account['type'] != 'chatgpt' ||
      (![
        account['email'],
        account['id'],
      ].any((v) => v is String && v.trim().isNotEmpty))) {
    throw const StudioGenerationStopped(directorSpendUnavailable);
  }
  return directorSpendFingerprint({
    'type': account['type'],
    'id': account['id'],
    'email': (account['email'] as String?)?.trim().toLowerCase(),
  });
}
