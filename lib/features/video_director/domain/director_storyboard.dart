import 'dart:math' as math;
import 'dart:convert';

import '../../../core/document/domain/project.dart';
import '../../../core/document/domain/scene_audio_rules.dart';
import '../../reference_studio/domain/reference_narration.dart';
import '../../scene_sync/domain/sync_document.dart';
import '../../script_studio/domain/studio_document.dart';
import 'director_project_audio.dart';

// Bounds cover an overview and a topic board per typical lesson, while keeping
// inference, prepared artwork and serialized source provenance bounded.
const directorMaxStoryBoards = 12;
const directorMaxStoryScenes = 36;
const directorMaxWordCorrections = 64;
const directorStoryKey = 'FlutterDirectorStory';
const directorStoryKeyLength = 80;
const directorStoryShortTextLength = 150;
const directorStoryPromptLength = 5000;
const directorCorrectionTextLength = 96;
const directorCorrectionReasonLength = 300;

/// A semantic plan rejection carries bounded context for the single repair
/// attempt and the director's explanation, without retaining source audio.
class DirectorStoryPlanFailure extends FormatException {
  DirectorStoryPlanFailure(
    super.message, {
    required this.code,
    Map<String, Object> details = const {},
  }) : details = Map.unmodifiable(details);
  final String code;
  final Map<String, Object> details;
  Map<String, Object> get diagnostic => {'code': code, ...details};
}

class DirectorNarrationTrack {
  DirectorNarrationTrack(List<DirectorProjectNarration> inputs) {
    var cursor = 0.0;
    for (final input in inputs) {
      final error = validateSceneAudio(input.source.clips);
      if (error != null) throw FormatException(error);
      for (var i = 0; i < input.source.clips.length; i++) {
        final clip = input.source.clips[i];
        final sourceIndex = _clips.length;
        _clips.add((cursor, input.source.scene.id, clip));
        for (final w in input.transcripts[i].words) {
          _wordSources.add(sourceIndex);
          _words.add(
            SpeechWord(
              w.text,
              cursor + (w.start - clip.start),
              cursor + (w.end - clip.start),
              w.confidence,
            ),
          );
        }
        cursor += clip.duration;
      }
    }
    duration = cursor;
    if (_clips.isEmpty ||
        _words.isEmpty ||
        !duration.isFinite ||
        duration <= 0) {
      throw const FormatException(
        'Project narration needs a valid transcript.',
      );
    }
    validateReferenceWordTimings(
      _words.map((w) => w.text).toList(),
      _words.map((w) => ReferenceWordTiming(w.start, w.end)).toList(),
    );
  }
  final _clips = <(double, String, SceneAudioClip)>[];
  final _words = <SpeechWord>[];
  final _wordSources = <int>[];
  late final double duration;
  List<SpeechWord> get words => List.unmodifiable(_words);
  String get text => _words.map((w) => w.text).join(' ');
  List<Map<String, Object>> get sources => [
    for (final c in _clips)
      {
        'sceneId': c.$2,
        'clipId': c.$3.id,
        'offset': c.$1,
        'duration': c.$3.duration,
        'trimStart': c.$3.clip.trimStart,
        'trimEnd': c.$3.clip.trimStart + c.$3.duration,
      },
  ];
  List<String> get encodedAudioSources => [
    for (final c in _clips) c.$3.clip.data,
  ];

  DirectorStoryAudio slice(int first, int last, List<SpeechWord> corrected) {
    final start = _boundaryAtWord(first);
    final end = last == _words.length - 1
        ? duration
        : _boundaryAtWord(last + 1);
    if (end <= start ||
        corrected.sublist(first, last + 1).any((w) => w.end > end + 1e-6)) {
      throw const FormatException('Recording boundaries need review');
    }
    final clips = <SceneAudioClip>[];
    final transcripts = <String, SpeechTranscript>{};
    for (final (sourceIndex, c) in _clips.indexed) {
      final a = math.max(start, c.$1), b = math.min(end, c.$1 + c.$3.duration);
      if (b <= a) continue;
      final original = c.$3.clip;
      final clip = SceneAudioClip(
        id: newId(),
        start: a - start,
        sourceDuration: c.$3.sourceDuration,
        clip: AudioClip(
          name: original.name,
          data: original.data,
          trimStart: a == c.$1
              ? original.trimStart
              : original.trimStart + (a - c.$1),
          trimEnd: b == c.$1 + c.$3.duration
              ? (original.trimEnd > 0
                    ? math.min(original.trimEnd, c.$3.sourceDuration)
                    : c.$3.sourceDuration)
              : original.trimStart + (b - c.$1),
          volume: original.volume,
          drawingOnly: original.drawingOnly,
          beforeLeveling: original.beforeLeveling,
        ),
      );
      clips.add(clip);
      transcripts[clip.id] = SpeechTranscript(
        engine: 'director-prepared-story',
        fingerprint: '${c.$2}:${c.$3.id}:$a:$b',
        words: [
          for (var i = first; i <= last; i++)
            if (_wordSources[i] == sourceIndex)
              SpeechWord(
                corrected[i].text,
                corrected[i].start - start,
                corrected[i].end - start,
                corrected[i].confidence,
              ),
        ],
      );
    }
    final transcript = SpeechTranscript(
      engine: 'director-prepared-story',
      fingerprint: transcripts.values.map((t) => t.fingerprint).join(':'),
      words: [
        for (final w in corrected.sublist(first, last + 1))
          SpeechWord(w.text, w.start - start, w.end - start, w.confidence),
      ],
    );
    final error = validateSceneAudio(clips);
    if (error != null) throw FormatException(error);
    return DirectorStoryAudio(end - start, clips, transcript, transcripts);
  }

  double _boundaryAtWord(int index) {
    if (index == 0) return 0;
    final source = _wordSources[index];
    // A new recording's leading pause belongs with its first spoken word.
    // Cutting at that word instead creates an untranscribable silence-only
    // fragment in the preceding scene. Within a recording, retain word cuts.
    return _wordSources[index - 1] == source
        ? _words[index].start
        : _clips[source].$1;
  }
}

class DirectorStoryAudio {
  DirectorStoryAudio(
    this.duration,
    List<SceneAudioClip> clips,
    this.transcript,
    Map<String, SpeechTranscript> byClip,
  ) : clips = List.unmodifiable(clips),
      byClip = Map.unmodifiable(byClip);
  final double duration;
  final List<SceneAudioClip> clips;
  final SpeechTranscript transcript;
  final Map<String, SpeechTranscript> byClip;
}

class DirectorStoryBoard {
  DirectorStoryBoard(Map<String, dynamic> json)
    : key = checkedText(json['key'], directorStoryKeyLength),
      // Older plans had one implicit topic per board. Do not infer grouping
      // from board names or change the validation of those saved plans.
      topic = checkedText(json['topic'] ?? json['key'], directorStoryKeyLength),
      title = checkedText(json['title'], directorStoryShortTextLength),
      prompt = checkedText(json['prompt'], directorStoryPromptLength),
      overview = json['role'] == 'overview' {
    if (!['overview', 'detail'].contains(json['role'])) {
      throw DirectorStoryPlanFailure(
        'Automatic plan contains an invalid board role. Use overview or detail.',
        code: 'invalid_board_role',
        details: {'board': key},
      );
    }
  }
  final String key, topic, title, prompt;
  final bool overview;
}

class DirectorStoryScene {
  DirectorStoryScene(Map<String, dynamic> json)
    : board = checkedText(json['board'], directorStoryKeyLength),
      focusNotes = List.unmodifiable([
        checkedText(json['focus'], directorStoryShortTextLength, empty: true),
      ]),
      first = json['firstWord'] as int,
      last = json['lastWord'] as int;
  DirectorStoryScene._merge(
    DirectorStoryScene previous,
    DirectorStoryScene next,
  ) : board = previous.board,
      first = previous.first,
      last = next.last,
      focusNotes = List.unmodifiable([
        ...previous.focusNotes,
        ...next.focusNotes,
      ]);
  final String board;
  final List<String> focusNotes;
  String get focus => focusNotes.where((f) => f.isNotEmpty).join('\n');
  final int first, last;
}

class DirectorStoryPlan {
  DirectorStoryPlan(Map<String, dynamic> json, DirectorNarrationTrack track)
    : _encoded = jsonEncode(json) {
    final raw = checkedList(json['scenes'], directorMaxStoryScenes);
    referenceNarrationSegments(raw, track.words.map((w) => w.text).toList());
    boards = List.unmodifiable(
      checkedList(
        json['boards'],
        directorMaxStoryBoards,
      ).map((b) => DirectorStoryBoard(object(b))),
    );
    final visits = <DirectorStoryScene>[];
    for (final value in raw) {
      final visit = DirectorStoryScene(object(value));
      // A contiguous explanation on one board needs one drawing schedule over
      // its whole speech window, not a rushed draw followed by duplicate holds.
      if (visits.isNotEmpty && visits.last.board == visit.board) {
        visits[visits.length - 1] = DirectorStoryScene._merge(
          visits.last,
          visit,
        );
      } else {
        visits.add(visit);
      }
    }
    scenes = List.unmodifiable(visits);
    final keys = boards.map((b) => b.key).toSet();
    if (boards.isEmpty) {
      throw DirectorStoryPlanFailure(
        'Automatic plan needs at least one board.',
        code: 'missing_boards',
      );
    }
    if (keys.length != boards.length) {
      throw DirectorStoryPlanFailure(
        'Automatic plan repeats a board key. Give each distinct board a unique key.',
        code: 'duplicate_board_key',
      );
    }
    for (final (i, scene) in scenes.indexed) {
      if (!keys.contains(scene.board)) {
        throw DirectorStoryPlanFailure(
          'Automatic plan refers to an unknown board. Use a declared board key.',
          code: 'unknown_board',
          details: {'scene': i, 'board': scene.board},
        );
      }
    }
    for (final board in boards) {
      if (!scenes.any((s) => s.board == board.key)) {
        throw DirectorStoryPlanFailure(
          'Automatic plan contains an unused board. Include it in the narration or remove it.',
          code: 'unused_board',
          details: {'board': board.key},
        );
      }
    }
    if (boards.where((b) => b.overview).length > 1) {
      throw DirectorStoryPlanFailure(
        'Automatic plan has multiple overview boards. Reuse one overview board key throughout the lesson.',
        code: 'multiple_overviews',
      );
    }
    final boardTopics = {for (final b in boards) b.key: b.topic};
    final detailTopics = boards
        .where((b) => !b.overview)
        .map((b) => b.topic)
        .toSet();
    if (detailTopics.length > 1) {
      final overview = boards.where((b) => b.overview).firstOrNull;
      if (overview == null) {
        throw DirectorStoryPlanFailure(
          'Automatic plan needs one shared overview board for multiple detail topics.',
          code: 'missing_overview',
        );
      }
      if (scenes.first.board != overview.key) {
        throw DirectorStoryPlanFailure(
          'Automatic plan must begin on the shared overview board.',
          code: 'overview_must_start',
          details: {'board': overview.key},
        );
      }
      String? previousDetail;
      String? previousTopic;
      var returned = true;
      for (final (i, scene) in scenes.indexed) {
        if (scene.board == overview.key) {
          returned = true;
        } else {
          final topic = boardTopics[scene.board]!;
          if (previousTopic != topic && !returned) {
            throw DirectorStoryPlanFailure(
              'Automatic plan switches detail topics without returning to the shared overview. Assign a spoken transition to that overview before the next detail board.',
              code: 'missing_overview_return',
              details: {
                'scene': i,
                'previousDetail': previousDetail!,
                'nextDetail': scene.board,
                'overview': overview.key,
              },
            );
          }
          previousDetail = scene.board;
          previousTopic = topic;
          returned = false;
        }
      }
    }
    corrections = List.unmodifiable(
      checkedList(
        json['corrections'],
        directorMaxWordCorrections,
      ).map((c) => object(c)),
    );
    final words = [...track.words];
    final seen = <int>{};
    for (final c in corrections) {
      final index = c['word'];
      final text = checkedText(c['text'], directorCorrectionTextLength);
      checkedText(c['reason'], directorCorrectionReasonLength);
      if (index is! int ||
          index < 0 ||
          index >= words.length ||
          !seen.add(index) ||
          text.split(RegExp(r'\s+')).length != 1) {
        throw const FormatException('Invalid transcript correction.');
      }
      final w = words[index];
      words[index] = SpeechWord(text, w.start, w.end, w.confidence);
    }
    correctedWords = List.unmodifiable(words);
    // Validate all audio intersections before image generation.
    audio = List.unmodifiable(
      scenes.map((s) => track.slice(s.first, s.last, words)),
    );
  }
  late final List<DirectorStoryBoard> boards;
  final String _encoded;
  Map<String, dynamic> get proposal =>
      jsonDecode(_encoded) as Map<String, dynamic>;
  late final List<DirectorStoryScene> scenes;
  late final List<Map<String, dynamic>> corrections;
  late final List<SpeechWord> correctedWords;
  late final List<DirectorStoryAudio> audio;
}
