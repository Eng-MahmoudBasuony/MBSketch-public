import '../../../core/document/domain/project.dart';

const sceneSyncKey = 'FlutterSceneSync';
const graphicSyncKey = graphicSynchronizationKey;
const syncFormatVersion = 1;
const syncTimeTolerance = .001;
const maxSyncWords = 12000;
const maxSyncElements = 600;

/// Shared explicit/inferred dependencies for semantic validation and scheduling.
List<String> syncRevealDependencies(Graphic graphic, ElementSpeechLink link) {
  final connection = graphic.sourceJson['FlutterConnection'];
  return {
    ...link.dependencies,
    if (connection is Map) ...[
      connection['from'] as String,
      connection['to'] as String,
    ],
  }.toList();
}

class SpeechWord {
  const SpeechWord(this.text, this.start, this.end, this.confidence);
  final String text;
  final double start, end, confidence;
  Map<String, dynamic> toJson() => {
    'text': text,
    'start': start,
    'end': end,
    'confidence': confidence,
  };
  factory SpeechWord.fromJson(Map<String, dynamic> j) {
    final text = j['text'];
    final start = j['start'], end = j['end'], confidence = j['confidence'];
    if (text is! String ||
        text.trim().isEmpty ||
        text.length > 1000 ||
        start is! num ||
        !start.isFinite ||
        start < 0 ||
        end is! num ||
        !end.isFinite ||
        end <= start ||
        confidence is! num ||
        !confidence.isFinite ||
        confidence < 0 ||
        confidence > 1) {
      throw const FormatException('Invalid speech timing.');
    }
    return SpeechWord(
      text,
      start.toDouble(),
      end.toDouble(),
      confidence.toDouble(),
    );
  }
}

class SpeechTranscript {
  SpeechTranscript({
    required List<SpeechWord> words,
    required this.engine,
    required this.fingerprint,
  }) : words = List.unmodifiable(words) {
    if (words.isEmpty ||
        words.length > maxSyncWords ||
        engine.isEmpty ||
        fingerprint.isEmpty) {
      throw const FormatException('Invalid speech timing.');
    }
    var last = 0.0;
    for (final w in words) {
      SpeechWord.fromJson(w.toJson());
      if (w.start < last - syncTimeTolerance) {
        throw const FormatException('Invalid speech timing.');
      }
      last = w.start;
    }
  }
  final List<SpeechWord> words;
  final String engine, fingerprint;
  double get end => words.fold(0, (v, w) => v > w.end ? v : w.end);
  Map<String, dynamic> toJson() => {
    'words': words.map((w) => w.toJson()).toList(),
    'engine': engine,
    'fingerprint': fingerprint,
  };
  factory SpeechTranscript.fromJson(Map<String, dynamic> j) => SpeechTranscript(
    words: (j['words'] as List)
        .map((w) => SpeechWord.fromJson(Map<String, dynamic>.from(w)))
        .toList(),
    engine: j['engine'] as String,
    fingerprint: j['fingerprint'] as String,
  );
}

enum SyncEmphasis { none, underline, ring, corners, pointer }

const maxAdditionalSpeechEmphases = 2;

/// Distinct teaching points within one drawing have independent spoken beats.
class SpeechEmphasis {
  const SpeechEmphasis({
    required this.kind,
    required this.word,
    required this.reason,
    this.region = const [0.0, 0.0, 1.0, 1.0],
  });
  final SyncEmphasis kind;
  final int word;
  final String reason;
  final List<double> region;
  bool validFor(int words) =>
      kind != SyncEmphasis.none &&
      word >= 0 &&
      word < words &&
      reason.length <= 600 &&
      region.length == 4 &&
      region.every((v) => v.isFinite && v >= 0 && v <= 1) &&
      region[2] > region[0] &&
      region[3] > region[1];
  Map<String, dynamic> toJson() => {
    'kind': kind.name,
    'word': word,
    'reason': reason,
    'region': region,
  };
}

class ElementSpeechLink {
  const ElementSpeechLink({
    required this.graphicId,
    required this.firstWord,
    required this.lastWord,
    required this.confidence,
    required this.reason,
    this.dependencies = const [],
    this.emphasis = SyncEmphasis.none,
    this.emphasisWord,
    this.additionalEmphases = const [],
    this.region = const [0.0, 0.0, 1.0, 1.0],
  });
  final String graphicId, reason;
  final int firstWord, lastWord;
  final double confidence;
  final List<String> dependencies;
  final SyncEmphasis emphasis;
  final int? emphasisWord;
  final List<SpeechEmphasis> additionalEmphases;

  /// Normalized sub-region, relative to the target graphic, not the canvas.
  final List<double> region;
  Map<String, dynamic> toJson() => {
    'graphicId': graphicId,
    'firstWord': firstWord,
    'lastWord': lastWord,
    'confidence': confidence,
    'reason': reason,
    'dependencies': dependencies,
    'emphasis': emphasis.name,
    'emphasisWord': emphasisWord ?? lastWord,
    'additionalEmphases': additionalEmphases.map((e) => e.toJson()).toList(),
    'region': region,
  };
}

class SyncCue {
  const SyncCue({
    required this.id,
    required this.graphicId,
    required this.start,
    required this.duration,
    required this.firstWord,
    required this.lastWord,
    this.emphasis = SyncEmphasis.none,
    this.reason = '',
    this.confidence = 1,
    this.pinStart = false,
    this.pinDuration = false,
    this.pinEmphasis = false,
    this.region = const [0.0, 0.0, 1.0, 1.0],
  });
  final String id, graphicId, reason;
  final double start, duration, confidence;
  final int firstWord, lastWord;
  final bool pinStart, pinDuration, pinEmphasis;
  final SyncEmphasis emphasis;
  final List<double> region;
  bool get isEmphasis => id != graphicId;
  double get end => start + duration;
  SyncCue copyWith({
    double? start,
    double? duration,
    bool? pinStart,
    bool? pinDuration,
    bool? pinEmphasis,
    SyncEmphasis? emphasis,
    int? firstWord,
    int? lastWord,
  }) => SyncCue(
    id: id,
    graphicId: graphicId,
    start: start ?? this.start,
    duration: duration ?? this.duration,
    firstWord: firstWord ?? this.firstWord,
    lastWord: lastWord ?? this.lastWord,
    reason: reason,
    confidence: confidence,
    region: region,
    pinStart: pinStart ?? this.pinStart,
    pinDuration: pinDuration ?? this.pinDuration,
    pinEmphasis: pinEmphasis ?? this.pinEmphasis,
    emphasis: emphasis ?? this.emphasis,
  );
  Map<String, dynamic> toJson() => {
    'id': id,
    'graphicId': graphicId,
    'start': start,
    'duration': duration,
    'firstWord': firstWord,
    'lastWord': lastWord,
    'reason': reason,
    'confidence': confidence,
    'pinStart': pinStart,
    'pinDuration': pinDuration,
    'pinEmphasis': pinEmphasis,
    'emphasis': emphasis.name,
    'region': region,
  };
  factory SyncCue.fromJson(Map<String, dynamic> j) => SyncCue(
    id: j['id'] as String,
    graphicId: j['graphicId'] as String,
    start: (j['start'] as num).toDouble(),
    duration: (j['duration'] as num).toDouble(),
    firstWord: j['firstWord'] as int,
    lastWord: j['lastWord'] as int,
    reason: j['reason'] as String? ?? '',
    confidence: (j['confidence'] as num? ?? 1).toDouble(),
    pinStart: j['pinStart'] == true,
    pinDuration: j['pinDuration'] == true,
    pinEmphasis: j['pinEmphasis'] == true,
    emphasis: SyncEmphasis.values.byName(j['emphasis'] as String),
    region: (j['region'] as List).map((v) => (v as num).toDouble()).toList(),
  );
}

class SyncIssue {
  const SyncIssue(this.message, {this.cueId, this.blocking = true});
  final String message;
  final String? cueId;
  final bool blocking;
}

class SyncSchedule {
  SyncSchedule(List<SyncCue> cues, List<SyncIssue> issues)
    : cues = List.unmodifiable(cues),
      issues = List.unmodifiable(issues);
  final List<SyncCue> cues;
  final List<SyncIssue> issues;
  bool get valid => !issues.any((i) => i.blocking);
}

/// Existing projects have no timing provenance. Only explicit pins and locked
/// graphics are anchors; the UI offers preserving all current timings separately.
List<SyncCue> existingSyncCues(Scene scene) {
  final raw = scene.sourceJson[sceneSyncKey];
  if (raw is! Map ||
      raw['version'] != syncFormatVersion ||
      raw['cues'] is! List) {
    return const [];
  }
  try {
    final byId = {for (final g in scene.graphics) g.id: g};
    var cursor = 0.0;
    final starts = <String, double>{};
    for (final g in scene.graphics.where((g) => g.visible)) {
      starts[g.id] = cursor + g.delay;
      cursor += g.delay + g.duration;
    }
    final currentOrder = {
      for (final entry in scene.graphics.indexed) entry.$2.id: entry.$1,
    };
    final result = (raw['cues'] as List)
        .map((v) {
          final cue = SyncCue.fromJson(Map<String, dynamic>.from(v));
          final g = byId[cue.id];
          final metadata = g?.sourceJson[graphicSyncKey];
          final current = metadata is Map && metadata['cue'] is Map
              ? SyncCue.fromJson(
                  Map<String, dynamic>.from(metadata['cue'] as Map),
                )
              : cue;
          if (g == null && current.isEmphasis) {
            return current.copyWith(
              emphasis: SyncEmphasis.none,
              pinEmphasis: true,
            );
          }
          if (g != null && !g.visible && current.isEmphasis) {
            return current.copyWith(
              emphasis: SyncEmphasis.none,
              pinEmphasis: true,
            );
          }
          if (g == null || !g.visible) return current;
          return current.copyWith(start: starts[g.id], duration: g.duration);
        })
        .where((c) => c.isEmphasis || byId.containsKey(c.id))
        .toList();
    int rank(SyncCue c) => currentOrder.containsKey(c.id)
        ? currentOrder[c.id]! * 2
        : (currentOrder[c.graphicId] ?? scene.graphics.length) * 2 + 1;
    result.sort((a, b) => rank(a).compareTo(rank(b)));
    return result;
  } catch (_) {
    return const [];
  }
}

/// Preserve explicit inspector timing edits in later synchronization sessions.
/// Other graphic edits keep their existing provenance untouched.
Graphic pinEditedSyncTiming(Graphic before, Graphic after) {
  final metadata = before.sourceJson[graphicSyncKey];
  if (metadata is! Map || metadata['cue'] is! Map) {
    return after;
  }
  try {
    final cue = SyncCue.fromJson(
      Map<String, dynamic>.from(metadata['cue'] as Map),
    );
    final manualMark =
        metadata['generated'] == true &&
        (before.svg != after.svg ||
            before.x != after.x ||
            before.y != after.y ||
            before.width != after.width ||
            before.height != after.height ||
            before.rotation != after.rotation ||
            before.color != after.color ||
            before.locked != after.locked ||
            before.visible != after.visible);
    if (before.delay == after.delay &&
        before.duration == after.duration &&
        !manualMark) {
      return after;
    }
    final pinned = cue.copyWith(
      start: cue.start + after.delay - before.delay,
      duration: after.duration,
      pinStart:
          cue.pinStart ||
          before.delay != after.delay ||
          (manualMark && after.locked),
      pinDuration:
          cue.pinDuration ||
          before.duration != after.duration ||
          (manualMark && after.locked),
      pinEmphasis: cue.pinEmphasis || manualMark,
    );
    return after.copyWith(
      sourceJson: freezeSource({
        ...after.sourceJson,
        graphicSyncKey: {
          ...metadata,
          if (manualMark) 'manualOverride': true,
          'cue': pinned.toJson(),
        },
      }),
    );
  } catch (_) {
    return after;
  }
}

/// Short vocabulary context improves code-switching without feeding the full
/// script as speech. It changes the analysis fingerprint; it is never timing.
String speechVocabulary(Scene scene, String script) {
  const maxVocabularyCharacters = 700;
  final parts = <String>{};
  for (final g in scene.graphics.where(
    (g) =>
        g.visible &&
        (g.sourceJson[graphicSyncKey] is! Map ||
            (g.sourceJson[graphicSyncKey] as Map)['generated'] != true),
  )) {
    parts.add(g.text ?? g.name);
  }
  parts.addAll(
    RegExp(r'[A-Za-z][A-Za-z0-9_.:/^-]{1,40}')
        .allMatches(script)
        .map((m) => m.group(0)!),
  );
  final result = (parts.toList()..sort()).join(', ');
  return result.length <= maxVocabularyCharacters
      ? result
      : result.substring(0, maxVocabularyCharacters);
}

String? validateSyncNumber(
  String? text, {
  required double maximum,
  bool integer = false,
}) {
  final value = double.tryParse(text ?? '');
  if (value == null ||
      !value.isFinite ||
      value < 0 ||
      value > maximum ||
      (integer && value != value.roundToDouble())) {
    return 'Invalid synchronization input.';
  }
  return null;
}
