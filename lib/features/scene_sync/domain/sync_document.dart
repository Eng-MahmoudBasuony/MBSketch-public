import '../../../core/document/domain/project.dart';

part 'speech_transcript.dart';
part 'sync_timing_metadata.dart';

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
