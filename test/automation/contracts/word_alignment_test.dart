import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/media/waveform_cubit.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/rendering/voice_clock.dart';
import 'package:mbsketch/core/rendering/waveform.dart';
import 'package:mbsketch/features/automation/domain/drawing_style.dart';
import 'package:mbsketch/features/automation/domain/narration/spoken_terms.dart';
import 'package:mbsketch/features/automation/domain/narration/sync_narration.dart';

import 'speech_fixture.dart';

import 'package:mbsketch/features/scene_sync/domain/sync_document.dart';

import 'narration_sync_test.dart' show audio, line;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('whole phrases respect pauses and token boundaries', () {
    final terms = SpokenTerms(const [
      SpeechWord('Ftp!', 0, .2, 1),
      SpeechWord('server', 1, 1.2, 1),
    ]);
    expect(terms.occurrences(['FTP']).single.start, 0);
    expect(terms.occurrences(['ftp server', 'serve']), isEmpty);
  });
  test('stroke progress freezes in gaps and malformed knots are rejected', () {
    final data = {
      'spans': [
        [0, 1],
        [2, 3],
      ],
      'strokes': [
        [.5, .25],
      ],
    };
    final clock = VoiceClock.read(data, 3)!;
    expect(clock.progress(1.7), .25);
    expect(clock.progress(2.5), .625);
    data['strokes'] = [
      [.5, .6],
      [.7, .4],
    ];
    expect(VoiceClock.read(data, 3), isNull);
  });
  const settings = ProjectSettings();
  late ArtworkStore store;
  late WaveformRepository repo;
  setUp(() {
    store = ArtworkStore();
    addTearDown(store.dispose);
    repo = WaveformRepository(
      decode: (_) async => Waveform(List.filled(150, .8), 3),
    );
  });
  test(
    'spoken initials and repeated Arabic aliases anchor once in order',
    () async {
      final layers = [
        for (final name in ['File Transfer Protocol', 'Server', 'Server'])
          line().copyWith(name: name),
      ];
      final scene = Scene(graphics: layers, audioClips: [audio]);
      final plan = await ScenePlan.build(scene, settings, store);
      final speech = SpeechFixture();
      final input = {
        'targets': [
          for (final g in layers.skip(1))
            {
              'graphicId': g.id,
              'terms': ['خادم'],
            },
        ],
      };
      final sync = await syncNarration(
        plan,
        settings,
        null,
        () => true,
        repository: repo,
        semantic: input,
        speech: () => speech,
      );
      expect(speech.closed, isTrue);
      expect(sync.details['unmatchedCount'], 0);
      expect(sync.details.toString(), isNot(contains('خادم')));
      final reopened = await ScenePlan.build(sync.scene, settings, store);
      for (final (i, t) in [.6, 1.2, 1.9].indexed) {
        expect(reopened.graphics[i].start, closeTo(t, 1e-6));
      }
      final again = await syncNarration(
        reopened,
        settings,
        null,
        () => true,
        repository: repo,
        semantic: input,
        speech: SpeechFixture.new,
      );
      expect(again.scene, same(sync.scene));
    },
  );
  test('no match and invalid targets fail before editing', () async {
    final scene = Scene(
      graphics: [line().copyWith(name: 'Unknown')],
      audioClips: [audio],
    );
    final plan = await ScenePlan.build(scene, settings, store);
    for (final (request, code) in [
      (<String, dynamic>{}, 'NO_WORD_MATCH'),
      (
        {
          'targets': [
            {
              'graphicId': 'missing',
              'terms': ['A'],
            },
          ],
        },
        'INVALID_WORD_TARGETS',
      ),
    ]) {
      await expectLater(
        syncNarration(
          plan,
          settings,
          null,
          () => true,
          repository: repo,
          semantic: request,
          speech: SpeechFixture.new,
        ),
        throwsA(isA<EditFailure>().having((e) => e.code, 'code', code)),
      );
    }
  });
}
