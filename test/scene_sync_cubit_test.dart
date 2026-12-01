import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/application/editor_cubit.dart';
import 'package:mbsketch/core/media/application/waveform_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/waveform.dart';
import 'package:mbsketch/features/scene_audio/presentation/audio_editor/scene_audio_cubit.dart';
import 'package:mbsketch/features/scene_sync/application/scene_sync_cubit.dart';
import 'package:mbsketch/features/scene_sync/domain/sync_document.dart';
import 'package:mbsketch/features/scene_sync/data/speech_engine.dart';
import 'package:mbsketch/features/scene_sync/data/scene_linker.dart';

class FakeSpeech implements SpeechTimingEngine {
  int analyses = 0, cancellations = 0;
  Completer<void>? gate;
  FormatException? preparationError;
  @override
  String get identity => 'fake native words';
  @override
  Future<bool> ready() async => true;
  @override
  Future<void> prepare(void Function(double) progress) async {
    if (preparationError != null) throw preparationError!;
  }

  @override
  Future<SpeechTranscript> analyze(
    SceneAudioClip clip, {
    required String language,
    String vocabulary = '',
  }) async {
    analyses++;
    await gate?.future;
    return SpeechTranscript(
      words: [
        for (var i = 0; i < clip.duration.floor(); i++)
          SpeechWord('term $i', clip.start + i, clip.start + i + .8, .9),
      ],
      engine: identity,
      fingerprint: '${clip.clip.data}:$language',
    );
  }

  @override
  Future<void> cancel() async {
    cancellations++;
  }

  @override
  Future<void> close() async {}
}

class FakeLinker implements SceneSpeechLinker {
  @override
  bool get supportsEmphasisReview => false;
  int calls = 0;
  @override
  Future<List<ElementSpeechLink>> link({
    required Scene scene,
    required SpeechTranscript transcript,
    required String script,
    required Uint8List image,
    Map<String, List<SyncEmphasis>> safeEmphasis = const {},
    Set<String> protectedRegionTargets = const {},
    List<SyncCue> rejectedEmphases = const [],
    List<ElementSpeechLink> baselineLinks = const [],
  }) async {
    calls++;
    return [
      for (var i = 0; i < scene.graphics.length; i++)
        ElementSpeechLink(
          graphicId: scene.graphics[i].id,
          firstWord: i * 6,
          lastWord: i * 6 + 5,
          confidence: .9,
          reason: 'education',
        ),
    ];
  }

  @override
  Future<void> cancel() async {}
}

class ReviewingLinker extends FakeLinker {
  @override
  bool get supportsEmphasisReview => true;
  Completer<void>? reviewGate;
  bool failReview = false;
  @override
  Future<List<ElementSpeechLink>> link({
    required Scene scene,
    required SpeechTranscript transcript,
    required String script,
    required Uint8List image,
    Map<String, List<SyncEmphasis>> safeEmphasis = const {},
    Set<String> protectedRegionTargets = const {},
    List<SyncCue> rejectedEmphases = const [],
    List<ElementSpeechLink> baselineLinks = const [],
  }) async {
    final links = await super.link(
      scene: scene,
      transcript: transcript,
      script: script,
      image: image,
    );
    if (rejectedEmphases.isNotEmpty) {
      await reviewGate?.future;
      if (failReview) throw const FormatException('unavailable');
      return links;
    }
    final first = links.first;
    return [
      ElementSpeechLink(
        graphicId: first.graphicId,
        firstWord: first.firstWord,
        lastWord: first.lastWord,
        confidence: first.confidence,
        reason: first.reason,
        emphasis: SyncEmphasis.underline,
        emphasisWord: 4,
      ),
      ...links.skip(1),
    ];
  }
}

class SyncFixture {
  SyncFixture({
    WaveformRepository? waveforms,
    FakeLinker? linker,
    this.denseCanvas = false,
  }) : waveforms = waveforms ?? WaveformRepository(),
       linker = linker ?? FakeLinker();
  final bool denseCanvas;
  final WaveformRepository waveforms;
  final art = ArtworkStore();
  late final editor = EditorCubit(
    art,
    project: DoodleProject(
      scenes: [
        Scene(
          id: 'scene',
          graphics: [
            denseCanvas
                ? Graphic(
                    id: 'a',
                    x: 0,
                    y: 0,
                    width: 960,
                    height: 540,
                    svg: '<svg width="960" height="540"><rect width="960" height="540" fill="black"/></svg>',
                  )
                : Graphic(
                    id: 'a',
                    x: 100,
                    y: 100,
                    svg: '<svg width="100" height="50"><path d="M1 1L90 40" stroke="black"/></svg>',
                  ),
            Graphic(
              id: 'b',
              x: 400,
              y: 100,
              svg: '<svg width="100" height="50"><path d="M1 1L90 40" stroke="black"/></svg>',
            ),
          ],
          audioClips: [
            const SceneAudioClip(
              id: 'clip',
              clip: AudioClip(name: 'speech.wav', data: 'AA=='),
              start: 0,
              sourceDuration: 20,
            ),
          ],
        ),
      ],
    ),
  );
  final speech = FakeSpeech();
  final FakeLinker linker;
  int snapshots = 0;
  late final draft = SceneSyncCubit(
    editor: editor,
    speech: speech,
    linker: linker,
    snapshot: () async {
      snapshots++;
      return Uint8List(1);
    },
    waveforms: waveforms,
  );
  Future<void> close() async {
    await draft.close();
    await editor.close();
    await art.dispose();
  }
}

void main() {
  for (final fail in [false, true]) {
    test(
      'unsafe free accents receive one optional review, cached analysis never repeats it, failure=$fail',
      () async {
        final linker = ReviewingLinker()..failReview = fail;
        final fixture = SyncFixture(linker: linker, denseCanvas: true);
        addTearDown(fixture.close);
        final project = fixture.editor.state.project;
        await fixture.draft.initialize();
        await fixture.draft.analyze();
        expect(linker.calls, 2);
        expect(fixture.speech.analyses, 1);
        expect(fixture.draft.state.canApply, true);
        expect(fixture.editor.state.project, same(project));
        expect(fixture.editor.canUndo, false);
        if (fail) {
          expect(
            fixture.draft.state.schedule!.issues.any(
              (i) => i.message.startsWith('Pen refinement was unavailable'),
            ),
            true,
          );
        }
        await fixture.draft.analyze();
        expect(linker.calls, 2);
        // The engine owns audio caching; this fake counts requests.
        expect(fixture.speech.analyses, 2);
      },
    );
  }
  test('input change cancels a late optional pen review without replacing the new draft', () async {
    final linker = ReviewingLinker()..reviewGate = Completer<void>();
    final fixture = SyncFixture(linker: linker, denseCanvas: true);
    addTearDown(fixture.close);
    await fixture.draft.initialize();
    final pending = fixture.draft.analyze();
    while (linker.calls < 2) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    fixture.draft.setInput(script: 'new explanation');
    linker.reviewGate!.complete();
    await pending;
    expect(fixture.draft.state.script, 'new explanation');
    expect(fixture.draft.state.scene, isNull);
    expect(fixture.editor.canUndo, false);
  });

  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'adding narration retains pinned choices and reports precise input errors',
    () async {
      final f = SyncFixture(
        waveforms: WaveformRepository(decode: (_) async => Waveform([0], 5)),
      );
      addTearDown(f.close);
      await f.draft.analyze();
      f.draft.editCue(
        f.draft.state.schedule!.cues.first.copyWith(
          duration: .75,
          pinDuration: true,
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 350));
      await f.draft.addAudio(
        SceneAudioFile('more.wav', () async => Uint8List.fromList([1, 2])),
      );
      await f.draft.analyze();
      expect(f.draft.state.schedule!.cues.first.duration, .75);
      expect(f.draft.state.schedule!.cues.first.pinDuration, true);
      await f.draft.addAudio(
        SceneAudioFile(
          'oversized.wav',
          () async => throw StateError('Must not read'),
          size: maxSceneAudioBytes + 1,
        ),
      );
      expect(f.draft.state.error, 'Audio is too large.');
      f.speech.preparationError = const FormatException(
        'Invalid speech model.',
      );
      await f.draft.downloadModel();
      expect(f.draft.state.error, 'Invalid speech model.');
      expect(f.editor.canUndo, false);
    },
  );
  test(
    'inverted word ranges block apply and retain both pending edits',
    () async {
      final f = SyncFixture();
      addTearDown(f.close);
      await f.draft.analyze();
      await f.draft.editWord('a', first: 4);
      await f.draft.editWord('a', last: 2);
      expect(f.draft.state.error, 'Invalid synchronization input.');
      f.draft.select('a', true);
      expect(f.draft.state.inputValid, false);
      expect(f.draft.state.canApply, false);
      expect(f.draft.apply(), false);
      expect(f.editor.canUndo, false);
      await f.draft.editWord('a', last: 5);
      expect(f.draft.state.error, null);
      expect(f.draft.state.links.first.firstWord, 4);
      expect(f.draft.state.links.first.lastWord, 5);
    },
  );
  test(
    'reopened projects reuse valid semantic links without a new image request',
    () async {
      final f = SyncFixture();
      addTearDown(f.close);
      await f.draft.analyze();
      expect(f.draft.apply(), true);
      await f.editor.rebuild();
      final linker = FakeLinker();
      var snapshots = 0;
      final reopened = SceneSyncCubit(
        editor: f.editor,
        speech: FakeSpeech(),
        linker: linker,
        waveforms: WaveformRepository(),
        snapshot: () async {
          snapshots++;
          return Uint8List(1);
        },
      );
      addTearDown(reopened.close);
      await reopened.initialize();
      await reopened.analyze();
      expect(reopened.state.error, null);
      expect(linker.calls, 0);
      expect(snapshots, 0);
      reopened.setInput(script: 'changed');
      await reopened.analyze();
      expect(linker.calls, 1);
    },
  );
  test('draft preview leaves project/history untouched; apply is one complete Undo/Redo', () async {
    final f = SyncFixture();
    addTearDown(f.close);
    final source = f.editor.state.project;
    expect(f.draft.state.semanticOrder, true);
    await f.draft.initialize();
    await f.draft.analyze();
    expect(f.draft.state.error, null);
    expect(f.draft.state.schedule!.valid, true);
    expect(f.draft.state.preview, isNotNull);
    expect(f.editor.state.project, same(source));
    expect(f.editor.canUndo, false);
    expect(f.draft.apply(), true);
    await f.editor.rebuild();
    final applied = f.editor.state.project;
    expect(f.editor.state.scene.sourceJson[sceneSyncKey], isNotNull);
    f.editor.undo();
    await f.editor.rebuild();
    expect(f.editor.state.project, same(source));
    expect(f.editor.canUndo, false);
    f.editor.redo();
    await f.editor.rebuild();
    expect(f.editor.state.project, same(applied));
  });
  test('same inputs reuse scene semantics and snapshot; local resync never reanalyzes', () async {
    final f = SyncFixture();
    addTearDown(f.close);
    await f.draft.analyze();
    final analyses = f.speech.analyses;
    await f.draft.resynchronize();
    expect(f.speech.analyses, analyses);
    expect(f.linker.calls, 1);
    expect(f.snapshots, 1);
    await f.draft.analyze();
    expect(f.linker.calls, 1);
    expect(f.snapshots, 1);
    f.draft.setInput(script: 'different meaning');
    await f.draft.analyze();
    expect(f.linker.calls, 2);
  });
  test('input changes and document edits reject late analysis; cancellation never commits', () async {
    final f = SyncFixture();
    addTearDown(f.close);
    f.speech.gate = Completer<void>();
    final pending = f.draft.analyze();
    await Future<void>.delayed(Duration.zero);
    f.draft.setInput(language: 'ar');
    f.speech.gate!.complete();
    await pending;
    expect(f.draft.state.preview, null);
    expect(f.editor.canUndo, false);
    f.speech.gate = null;
    await f.draft.analyze();
    f.editor.updateGraphic(
      f.editor.state.scene.graphics.first.copyWith(x: 150),
    );
    expect(f.draft.current, false);
    expect(f.draft.apply(), false);
  });
  test('rapid timing edits debounce plan preparation and retain the final pinned value', () async {
    final f = SyncFixture();
    addTearDown(f.close);
    await f.draft.analyze();
    final original = f.editor.state.project;
    final c = f.draft.state.schedule!.cues.first;
    // Subscribe before either edit. Debouncing is followed by asynchronous
    // artwork/plan preparation, whose completion is not a fixed wall-clock
    // deadline on a loaded native test host.
    final prepared = f.draft.stream
        .firstWhere((state) => state.preview != null && !state.busy)
        .timeout(const Duration(seconds: 5));
    f.draft.editCue(c.copyWith(duration: 1.2, pinDuration: true));
    f.draft.editCue(c.copyWith(duration: 1.4, pinDuration: true));
    expect(f.draft.state.preview, null);
    final ready = await prepared;
    await ready.preview!;
    expect(ready.error, isNull);
    expect(f.draft.state.schedule!.cues.first.duration, 1.4);
    expect(f.draft.state.schedule!.cues.first.pinDuration, true);
    expect(f.draft.state.preview, isNotNull);
    expect(f.editor.state.project, same(original));
    final analyses = f.speech.analyses;
    f.draft.select('b', true);
    await f.draft.resynchronize(selectedOnly: true);
    expect(f.draft.state.schedule!.cues.first.duration, 1.4);
    expect(f.speech.analyses, analyses);
  });
  test(
    'no-op document commit creates no history and stale reload is rejected',
    () async {
      final f = SyncFixture();
      addTearDown(f.close);
      final original = f.editor.state.project;
      expect(
        f.editor.applySceneSynchronization(
          source: original,
          epoch: f.editor.documentEpoch,
          revision: f.editor.state.revision,
          scene: f.editor.state.scene,
        ),
        true,
      );
      expect(f.editor.canUndo, false);
      final epoch = f.editor.documentEpoch;
      f.editor.load(original);
      expect(
        f.editor.applySceneSynchronization(
          source: original,
          epoch: epoch,
          revision: f.editor.state.revision,
          scene: f.editor.state.scene,
        ),
        false,
      );
    },
  );
}
