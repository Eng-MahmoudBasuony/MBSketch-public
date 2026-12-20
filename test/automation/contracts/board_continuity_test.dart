import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/board_action.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/rendering/voice_clock.dart';
import 'package:mbsketch/features/automation/domain/direction/board_director.dart';
import 'package:mbsketch/features/automation/domain/direction/transfer_intent.dart';
import 'package:mbsketch/features/automation/domain/narration/video_script.dart';
import 'package:mbsketch/features/automation/domain/narration/voice_schedule.dart';
import 'package:mbsketch/features/automation/domain/video_storyboard.dart';

import 'storyboard_fixture.dart';

DoodleProject roundTrip({String secondFile = 'file'}) {
  final rows = [
    for (final file in ['file', secondFile])
      scene([subject('Laptop', 0), subject('Server', 300), subject(file, 150)]),
  ];
  final script = VideoScript.parse({
    'voice': 'Majed',
    'title': 'test',
    'scenes': [
      for (final line in [
        'نرفع الملف من العميل إلى الخادم',
        'نرسل الملف من الخادم إلى الحاسوب',
      ])
        [
          {'text': line, 'layers': 3},
        ],
    ],
  }, rows);
  final board = VideoStoryboard().build(DoodleProject(), rows);
  return DoodleProject.decode(
    directBoard(board, rows, script).project.encode(),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ArtworkStore store;
  setUp(() => store = ArtworkStore());
  tearDown(() => store.dispose());
  test(
    'Arabic and English commands or negation do not imply a file transfer',
    () {
      expect(
        transferIntent('يرسل العميل الملف من الحاسوب إلى الخادم'),
        TransferIntent.upload,
      );
      expect(
        transferIntent('move file from server to PC'),
        TransferIntent.download,
      );
      for (final text in [
        'يرسل العميل امر التخزين من العميل إلى الخادم',
        'لم نرفع الملف',
        'Do not download',
        'send commands from PC to server',
      ]) {
        expect(transferIntent(text), isNull, reason: text);
      }
    },
  );
  test(
    'delivery persists only for the same file returning from the same device',
    () {
      final scenes = roundTrip().scenes;
      final file = scenes.last.graphics.last;
      expect(file.sourceJson[boardKeepKey], scenes.first.graphics.last.id);
      expect(file.route, (
        scenes.last.graphics[1].id,
        scenes.last.graphics.first.id,
      ));
      expect(
        roundTrip(secondFile: 'new.pdf').scenes.last.graphics.last.carried,
        false,
      );
    },
  );
  test(
    'static layers yield time only within the current spoken line',
    () async {
      final board = roundTrip();
      final scene = await ScenePlan.build(
        board.scenes.last,
        board.settings,
        store,
      );
      final schedule = VoiceSchedule(30);
      const spans = [(start: .2, end: 1.2), (start: 1.8, end: 3.2)];
      schedule.add(scene.graphics, spans);
      final layers = schedule.replacements.values;
      expect(layers.where((g) => g.staticCarry).map((g) => g.duration), [0, 0]);
      final file = layers.singleWhere((g) => g.route != null);
      expect(file.delay, .2);
      expect(file.duration, 3);
      final clock = VoiceClock.read(
        file.sourceJson[voiceClockKey],
        file.duration,
      )!;
      expect(clock.progress(1.1), clock.progress(1.5));
      expect(schedule.cursor, 3.2);
      final hold = VoiceSchedule(30)
        ..add(scene.graphics.take(2).toList(), spans);
      expect(hold.cursor, 3.2);
    },
  );
  test(
    'moving artwork leaves no duplicate at rest and seeks deterministically',
    () async {
      final board = roundTrip();
      final scene = await ScenePlan.build(
        board.scenes.last,
        board.settings,
        store,
      );
      final file = scene.graphics.last;
      Future<int> centerAlpha(double time) async {
        final recorder = PictureRecorder();

        DoodleRenderer(store).paintInk(
          Canvas(recorder),
          board.settings,
          scene.graphics,
          time,
          showHand: false,
        );
        final picture = recorder.endRecording();
        final image = await picture.toImage(420, 120);
        picture.dispose();
        final bytes = await image.toByteData();
        image.dispose();
        return bytes!.getUint8((50 * 420 + 200) * 4 + 3);
      }

      expect(await centerAlpha(file.start), 0);
      expect(
        await centerAlpha(file.start + file.duration / 2),
        greaterThan(200),
      );
      expect(await centerAlpha(file.playbackEnd), 0);
      expect(await centerAlpha(0), 0);
    },
  );
}
