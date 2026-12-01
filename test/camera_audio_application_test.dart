import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/scene_audio/application/use_cases/audio_edit_application.dart';
import 'package:mbsketch/features/camera_workspace/domain/camera_edit_validation.dart';
import 'package:mbsketch/features/editor/application/editor_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/focus/domain/focus_effect.dart';

// Transaction unit tests retain the actual Cubit/history but avoid invoking
// independent artwork/audio compilation. The 27 real-consumer tests cover it.
class TransactionEditor extends EditorCubit {
  TransactionEditor(super.artworks, {super.project});
  @override
  Future<void> rebuild() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'camera validation preserves values, source metadata and zoom clamp',
    () {
      final values = CameraMove(id: 'camera', start: 1, end: 3).toJson();
      values['StartZoom'] = -2;
      values['LegacyMetadata'] = {'preserved': true};
      final result = validateCameraEdit(values, Scene());
      expect(result.id, 'camera');
      expect(result.start, 1);
      expect(result.end, 3);
      expect(result.fromZoom, .01);
      expect(result.sourceJson['LegacyMetadata'], {'preserved': true});
    },
  );
  test('camera validation retains both invalid time FormatExceptions', () {
    for (final values in [
      CameraMove(start: -1, end: 3).toJson(),
      CameraMove(start: 2, end: 2).toJson(),
    ]) {
      expect(
        () => validateCameraEdit(values, Scene()),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            'Camera end must follow its start.',
          ),
        ),
      );
    }
  });
  test(
    'camera overlap preserves touching, disabled and persistent policies',
    () {
      for (final returns in [false, true]) {
        final focus = FocusEffect(
          id: 'focus',
          targetId: 'target',
          start: 1,
          returnToStart: returns,
          enabled: false,
        );
        final existing = CameraMove(
          sourceJson: {
            FocusEffect.key: focus.toJson(),
            'FlutterFocusDisabled': true,
          },
        );
        final scene = Scene(cameras: [existing]);
        expect(
          validateCameraEdit(CameraMove(start: 0, end: 1).toJson(), scene).end,
          1,
        );
        expect(
          () =>
              validateCameraEdit(CameraMove(start: 1, end: 2).toJson(), scene),
          throwsA(
            isA<FormatException>().having(
              (e) => e.message,
              'message',
              'Focus overlaps an existing camera effect. Choose another time.',
            ),
          ),
        );
        if (returns) {
          expect(
            validateCameraEdit(
              CameraMove(start: focus.end, end: focus.end + 1).toJson(),
              scene,
            ).start,
            focus.end,
          );
        } else {
          expect(
            () => validateCameraEdit(
              CameraMove(start: 100, end: 101).toJson(),
              scene,
            ),
            throwsFormatException,
          );
        }
      }
    },
  );

  const originalClip = AudioClip(
    name: 'original',
    data: 'original-bytes',
    volume: .35,
  );
  late ArtworkStore art;
  late TransactionEditor editor;
  setUp(() {
    art = ArtworkStore();
    editor = TransactionEditor(
      art,
      project: DoodleProject(
        music: originalClip,
        scenes: [Scene(voiceover: originalClip)],
      ),
    );
  });
  tearDown(() async {
    await editor.close();
    await art.dispose();
  });
  void apply(String? result, bool voice, {double start = .5, double end = 2}) =>
      applyAudioEdit(
        editor,
        original: originalClip,
        result: result,
        voice: voice,
        start: start,
        end: end,
        volume: .6,
        drawingOnly: true,
      );
  test('audio cancel/null returns without validation or history', () {
    final before = editor.state.project;
    for (final result in [null, 'cancel']) {
      apply(result, true, start: -1, end: -2);
      expect(editor.state.project, same(before));
    }
    editor.undo();
    expect(editor.state.project, same(before));
  });
  test('audio Apply retains original invalid-trim errors without mutation', () {
    final before = editor.state.project;
    for (final range in [(-1.0, 2.0), (0.0, -1.0), (2.0, 2.0)]) {
      expect(
        () => apply('apply', false, start: range.$1, end: range.$2),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            'Audio trim end must follow its start.',
          ),
        ),
      );
      expect(editor.state.project, same(before));
    }
  });
  for (final voice in [false, true]) {
    test(
      'audio Remove bypasses only Apply validation with one history voice=$voice',
      () {
        final before = editor.state.project;
        apply('remove', voice, start: -1, end: -2);
        final removed = editor.state.project;
        expect(voice ? editor.state.scene.voiceover : removed.music, isNull);
        expect(
          voice ? removed.music : editor.state.scene.voiceover,
          same(originalClip),
        );
        editor.undo();
        expect(editor.state.project, same(before));
        editor.redo();
        expect(editor.state.project, same(removed));
      },
    );
    test('audio applies captured bytes to latest target voice=$voice', () {
      final current = DoodleProject(
        title: 'Current target',
        scenes: [Scene(id: 'latest')],
      );
      editor.load(current);
      apply('apply', voice, end: 0);
      final applied = editor.state.project;
      final next = (voice ? editor.state.scene.voiceover : applied.music)!;
      expect(applied.id, current.id);
      expect(applied.title, current.title);
      expect(editor.state.scene.id, 'latest');
      expect(next.data, same(originalClip.data));
      expect(next.name, originalClip.name);
      expect(next.trimStart, .5);
      expect(next.trimEnd, 0);
      expect(next.volume, .6);
      expect(next.drawingOnly, true);
      editor.undo();
      expect(editor.state.project, same(current));
      editor.undo();
      expect(editor.state.project, same(current));
      editor.redo();
      expect(editor.state.project, same(applied));
    });
  }
}
