import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/media/application/waveform_cubit.dart';
import 'package:mbsketch/core/rendering/waveform.dart';
import 'package:mbsketch/features/scene_sync/application/use_cases/read_sync_script.dart';
import 'package:mbsketch/features/scene_sync/domain/sync_input_selection.dart';
import 'package:mbsketch/core/document/domain/scene_audio_rules.dart';

import 'scene_sync_cubit_test.dart' show SyncFixture;

class _Inputs implements SyncInputSelection {
  _Inputs({this.script, this.audio});
  final Future<SyncInputFile?> Function()? script;
  final Future<List<SyncInputFile>> Function()? audio;
  int scriptCalls = 0, audioCalls = 0;
  @override
  Future<SyncInputFile?> selectScript() async {
    scriptCalls++;
    return script?.call();
  }

  @override
  Future<List<SyncInputFile>> selectAudio() async {
    audioCalls++;
    return await audio?.call() ?? [];
  }
}

SyncInputFile _script(String text) {
  final bytes = Uint8List.fromList(utf8.encode(text));
  return SyncInputFile(
    name: 'script.txt',
    length: () async => bytes.length,
    read: () async => bytes,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'script reader enforces metadata and actual byte bounds and strict UTF8',
    () async {
      const reader = ReadSyncScript();
      var reads = 0;
      final oversized = SyncInputFile(
        name: 'large.txt',
        length: () async => ReadSyncScript.maxBytes + 1,
        read: () async {
          reads++;
          return Uint8List(1);
        },
      );
      await expectLater(reader(oversized), throwsFormatException);
      expect(reads, 0);
      await expectLater(
        reader(
          SyncInputFile(
            name: 'grew.txt',
            length: () async => 1,
            read: () async => Uint8List(ReadSyncScript.maxBytes + 1),
          ),
        ),
        throwsFormatException,
      );
      await expectLater(
        reader(
          SyncInputFile(
            name: 'invalid.txt',
            length: () async => 1,
            read: () async => Uint8List.fromList([0xff]),
          ),
        ),
        throwsFormatException,
      );
      final text = List.filled(16000, 'أ').join();
      expect(await reader(_script(text)), text);
    },
  );

  test('pending chooser blocks duplicates; cancel rejects its late source without reads', () async {
    final fixture = SyncFixture();
    addTearDown(fixture.close);
    final gate = Completer<SyncInputFile?>();
    final inputs = _Inputs(script: () => gate.future);
    final project = fixture.editor.state.project;
    var lengths = 0, reads = 0;
    final pending = fixture.draft.importScript(inputs);
    expect(fixture.draft.state.inputPending, true);
    await fixture.draft.importScript(inputs);
    await fixture.draft.importAudio(inputs);
    await fixture.draft.analyze();
    expect(inputs.scriptCalls, 1);
    expect(inputs.audioCalls, 0);
    expect(fixture.speech.analyses, 0);
    await fixture.draft.cancel();
    expect(fixture.draft.state.inputPending, false);
    gate.complete(
      SyncInputFile(
        name: 'late.txt',
        length: () async {
          lengths++;
          return 1;
        },
        read: () async {
          reads++;
          return Uint8List(1);
        },
      ),
    );
    expect(await pending, isNull);
    expect(lengths, 0);
    expect(reads, 0);
    expect(fixture.editor.state.project, same(project));
    expect(fixture.editor.canUndo, false);
  });

  test(
    'draft edit or close during length lookup skips lazy script reading',
    () async {
      for (final close in [false, true]) {
        final fixture = SyncFixture();
        addTearDown(fixture.close);
        final length = Completer<int>(), started = Completer<void>();
        var reads = 0;
        final pending = fixture.draft.importScript(
          _Inputs(
            script: () async => SyncInputFile(
              name: 'pending.txt',
              length: () {
                started.complete();
                return length.future;
              },
              read: () async {
                reads++;
                return Uint8List(1);
              },
            ),
          ),
        );
        await started.future;
        if (close) {
          await fixture.draft.close();
        } else {
          fixture.draft.setInput(script: 'new manual draft');
        }
        length.complete(1);
        expect(await pending, isNull);
        expect(reads, 0);
        if (!close) {
          expect(fixture.draft.state.script, 'new manual draft');
          expect(fixture.draft.state.inputPending, false);
        }
      }
    },
  );

  test('failed import preserves independent validation; successful retry clears only input error', () async {
    final fixture = SyncFixture();
    addTearDown(fixture.close);
    fixture.draft.setFieldValidity('word', false);
    final failure = _Inputs(script: () async => throw StateError('chooser'));
    expect(await fixture.draft.importScript(failure), isNull);
    expect(fixture.draft.state.inputError, 'Could not read the script.');
    expect(fixture.draft.state.error, 'Invalid synchronization input.');
    expect(fixture.draft.state.inputValid, false);
    expect(
      await fixture.draft.importScript(
        _Inputs(script: () async => _script('شرح جديد')),
      ),
      'شرح جديد',
    );
    expect(fixture.draft.state.inputError, isNull);
    expect(fixture.draft.state.inputValid, false);
    expect(fixture.draft.state.displayError, 'Invalid synchronization input.');
    expect(fixture.editor.canUndo, false);
  });

  test('audio sources append sequentially to local draft and preserve document history', () async {
    final fixture = SyncFixture(
      waveforms: WaveformRepository(decode: (_) async => Waveform([], 2)),
    );
    addTearDown(fixture.close);
    final project = fixture.editor.state.project;
    final inputs = _Inputs(
      audio: () async => [
        SyncInputFile(
          name: 'one.wav',
          length: () async => 2,
          read: () async => Uint8List.fromList([1, 2]),
        ),
        SyncInputFile(
          name: 'two.wav',
          length: () async => 2,
          read: () async => Uint8List.fromList([3, 4]),
        ),
      ],
    );
    await fixture.draft.importAudio(inputs);
    expect(fixture.draft.state.clips.map((clip) => clip.clip.name), [
      'speech.wav',
      'one.wav',
      'two.wav',
    ]);
    expect(fixture.draft.state.clips.map((clip) => clip.start), [0, 20, 22]);
    expect(fixture.draft.state.inputPending, false);
    expect(fixture.draft.state.error, isNull);
    expect(fixture.editor.state.project, same(project));
    expect(fixture.editor.canUndo, false);
  });

  test(
    'oversized audio input preserves reviewed preview and never reads bytes',
    () async {
      final fixture = SyncFixture();
      addTearDown(fixture.close);
      await fixture.draft.analyze();
      fixture.draft.setReviewed(true);
      final schedule = fixture.draft.state.schedule;
      var reads = 0;
      await fixture.draft.importAudio(
        _Inputs(
          audio: () async => [
            SyncInputFile(
              name: 'large.wav',
              length: () async => maxSceneAudioBytes + 1,
              read: () async {
                reads++;
                return Uint8List(1);
              },
            ),
          ],
        ),
      );
      expect(reads, 0);
      expect(fixture.draft.state.error, isNull);
      expect(fixture.draft.state.inputError, 'Audio is too large.');
      expect(fixture.draft.state.schedule, same(schedule));
      expect(fixture.draft.state.canApplyReviewed, true);
      expect(fixture.draft.applyReviewed(), true);
      expect(fixture.draft.applyReviewed(), false);
      expect(fixture.editor.canUndo, true);
    },
  );

  test(
    'review evidence is immutable and resets on a new input draft',
    () async {
      final fixture = SyncFixture();
      addTearDown(fixture.close);
      await fixture.draft.analyze();
      expect(fixture.draft.applyReviewed(), false);
      fixture.draft.setReviewed(true);
      final reviewed = fixture.draft.state;
      fixture.draft.setInput(script: 'new script');
      expect(reviewed.reviewed, true);
      expect(fixture.draft.state.reviewed, false);
      expect(fixture.draft.state.canApplyReviewed, false);
      expect(fixture.draft.applyReviewed(), false);
      expect(fixture.editor.canUndo, false);
    },
  );
}
