import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/contour_ink.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/features/automation/domain/drawing_style.dart';
import 'package:mbsketch/features/automation/domain/quality/video_review.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Artwork art;
  setUp(() {
    final path = Path()
      ..moveTo(0, 30)
      ..lineTo(900, 30);
    final builder = InkMotionBuilder()..add(path.computeMetrics().first, 3);
    final recorder = PictureRecorder();
    Canvas(recorder);
    art = Artwork(
      recorder.endRecording(),
      const Size(900, 60),
      [path],
      [],
      writing: builder.build(),
    );
    addTearDown(art.dispose);
  });

  ProjectPlan build(
    List<Graphic> graphics, {
    List<SceneAudioClip> clips = const [],
    List<CameraMove> moves = const [],
  }) {
    final scene = Scene(graphics: graphics, audioClips: clips, cameras: moves);
    final video = DoodleProject(
      scenes: [scene],
      settings: const ProjectSettings(hand: 2),
    );
    final layers = <GraphicPlan>[];
    double time = 0;
    for (final g in graphics) {
      layers.add(GraphicPlan(g, art, time, g.duration));
      time += g.duration;
    }
    final segment = SceneSegment(
      ScenePlan(scene, layers, time),
      0,
      0,
      Transition.none,
    );
    return ProjectPlan(video, [segment], time);
  }

  Graphic label(double y) =>
      Graphic(text: 'A', x: 20, y: y, width: 900, height: 60, duration: 2);
  List codes(Map result) =>
      (result['issues'] as List).map((v) => v['code']).toList();

  test('review is deterministic, read only and aborts stale work', () async {
    final board = build([label(20), label(120)]);
    final original = board.project.toJson();
    final report = await reviewVideo(board, () => true);
    expect(report['status'], 'clear');
    expect(report['trackedLayers'], 2);
    expect(await reviewVideo(board, () => true), report);
    expect(board.project.toJson(), original);
    await expectLater(
      reviewVideo(board, () => false),
      throwsA(isA<EditFailure>()),
    );
  });

  test('locates subtitle overlap and clipped text at a held zoom', () async {
    final board = build(
      [label(220), label(222)],
      moves: [
        CameraMove(
          start: 1,
          end: 2,
          fromX: 480,
          fromY: 270,
          toX: 480,
          toY: 270,
          fromZoom: 1,
          toZoom: 2,
        ),
      ],
    );
    final report = await reviewVideo(board, () => true);
    expect(codes(report), containsAll(['textOverlap', 'croppedCaption']));
    final finding = (report['issues'] as List).first;
    expect(finding['seconds'], 2);
    expect(finding['layer'], 2);
    expect(finding['otherLayer'], 1);
  });

  test(
    'detects narration collisions, truncation and missing alignment',
    () async {
      final board = build(
        [label(20)],
        clips: [
          for (final t in [0.0, 1.0])
            SceneAudioClip(
              id: '$t',
              start: t,
              sourceDuration: 2,
              clip: const AudioClip(name: 'voice', data: ''),
            ),
        ],
      );
      final report = await reviewVideo(board, () => true);
      expect(
        codes(report),
        containsAll([
          'overlappingSpeech',
          'truncatedSpeech',
          'missingSpeechClock',
        ]),
      );
    },
  );

  test('flags implausible visible travel and offscreen tip', () async {
    final board = build([label(30).copyWith(duration: .1, x: 820)]);
    final report = await reviewVideo(board, () => true);
    expect(
      codes(report),
      containsAll(['textOutsideBoard', 'rapidTipTravel', 'tipOutsideFrame']),
    );
  });
  test('caps detail size while preserving total counts', () async {
    final report = await reviewVideo(
      build(List.generate(12, (_) => label(30))),
      () => true,
    );
    expect((report['issues'] as List).length, 48);
    expect(report['omitted'], 18);
  });
}
