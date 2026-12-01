import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/features/focus/domain/focus_effect.dart';
import 'package:mbsketch/features/focus/domain/focus_targets.dart';
import 'package:mbsketch/features/camera_workspace/presentation/camera_editor/camera_draft_cubit.dart';
import 'package:mbsketch/features/timeline_view/presentation/timeline/widgets/scene_filmstrip.dart';

void main() {
  final settings = ProjectSettings();
  CameraDraftCubit draft(
    Scene scene, {
    CameraMove? original,
    FocusEffect? focus,
    List<String> targets = const [],
  }) => CameraDraftCubit(
    scene: scene,
    settings: settings,
    sourcePlan: ScenePlan(scene, [], 20),
    targets: targets,
    original: original,
    focus: focus,
  );
  test('free camera draft leaves source untouched, keeps identity metadata and unchanged save', () async {
    final camera = CameraMove(
      id: 'existing',
      sourceJson: {'UserMetadata': 42},
      start: 2,
      end: 4,
    );
    final other = CameraMove(id: 'other', start: 5, end: 7);
    final scene = Scene(cameras: [camera, other]);
    final d = draft(scene, original: camera);
    expect(d.result(), same(scene));
    d.frame(const Offset(123, 456), 2);
    final result = d.result()!;
    expect(scene.cameras.first, same(camera));
    expect(result.cameras.first.id, camera.id);
    expect(result.cameras.first.sourceJson['UserMetadata'], 42);
    expect(result.cameras.last, same(other));
    expect(d.result(remove: true)!.cameras, [other]);
    await d.close();
  });
  test('focus draft keeps captured framing and track IDs; deleting removes complete effect', () async {
    final f = FocusEffect.selection(
      id: 'focus',
      targetIds: ['missing'],
      start: 1,
      framing: const FocusFraming(Offset(120, 130), 2, .15),
    );
    final moves = f.compile(Scene(), settings);
    final scene = Scene(cameras: moves);
    final d = draft(scene, original: moves.first);
    expect(d.state.error, isNull);
    expect(d.result(), same(scene));
    d.timing(hold: 3);
    expect(d.result()!.cameras.first.id, moves.first.id);
    expect(d.result(remove: true)!.cameras, isEmpty);
    await d.close();
  });
  test(
    'invalid timing and focus overlap cannot produce a committed draft',
    () async {
      final f = FocusEffect.selection(
        id: 'focus',
        targetIds: ['missing'],
        start: 1,
        framing: const FocusFraming(Offset(120, 130), 2, .15),
      );
      final scene = Scene(cameras: f.compile(Scene(), settings));
      final d = draft(scene);
      d.timing(start: 1, duration: 2);
      expect(d.state.error, isNotNull);
      expect(d.result(), isNull);
      d.timing(start: 10, duration: 2);
      expect(d.state.error, isNull);
      d.timing(duration: 0);
      expect(d.result(), isNull);
      await d.close();
    },
  );
  test('disabled free camera can be adjusted across focus timing, but enabling validates conflicts', () async {
    final focus = FocusEffect.selection(
      id: 'focus',
      targetIds: ['missing'],
      start: 1,
      framing: const FocusFraming(Offset(100, 100), 2, .15),
    );
    final disabled = CameraMove(
      id: 'disabled',
      start: 1,
      end: 2,
      sourceJson: {'FlutterFocusDisabled': true},
    );
    final scene = Scene(
      cameras: [...focus.compile(Scene(), settings), disabled],
    );
    final d = draft(scene, original: disabled);
    expect(d.state.error, isNull);
    d.timing(duration: 2.5);
    expect(d.result()!.cameras.last.enabled, false);
    d.timing(duration: 0);
    expect(d.result(), isNull);
    await d.close();
  });
  test('filmstrip samples advance inside scene and remain bounded', () {
    expect(FilmstripLimits.samples(10, 300), [2.5, 5, 7.5, 10]);
    expect(
      FilmstripLimits.samples(10, 100000).length,
      FilmstripLimits.maxSamples,
    );
    expect(FilmstripLimits.samples(0, 10), [0]);
  });
}
