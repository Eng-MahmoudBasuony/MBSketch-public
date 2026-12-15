import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/features/scene_settings/presentation/scene_settings/scene_settings_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/focus/domain/focus_effect.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ArtworkStore art;
  late EditorCubit editor;
  late SceneSettingsCubit draft;
  setUp(() {
    art = ArtworkStore();
    editor = EditorCubit(
      art,
      project: DoodleProject(scenes: [Scene(id: 'A')]),
    );
    draft = SceneSettingsCubit(editor);
  });
  tearDown(() async {
    await draft.close();
    await editor.close();
    await art.dispose();
  });
  test('no-op and cancelling draft leave document and history untouched', () {
    final original = editor.state.project;
    expect(draft.apply(), true);
    expect(editor.state.project, same(original));
    expect(editor.canUndo, false);
    draft.update(draft.state.scene.copyWith(name: 'local'));
    expect(editor.state.project, same(original));
  });
  test(
    'apply keeps current artwork, narration and unrelated document fields',
    () {
      final source = editor.state.scene;
      draft.update(source.copyWith(name: 'local', holdDuration: 2));
      final graphic = Graphic(id: 'new-art', text: 'English العربية');
      const voice = AudioClip(name: 'voice', data: 'AQ==');
      final current = editor.state.project.copyWith(
        title: 'new title',
        scenes: [
          source.copyWith(
            graphics: [graphic],
            voiceover: voice,
            holdDuration: 3,
          ),
        ],
      );
      editor.change(current);
      expect(draft.apply(), true);
      final applied = editor.state.project;
      expect(applied.title, 'new title');
      expect(editor.state.scene.graphics.single, same(graphic));
      expect(editor.state.scene.voiceover, same(voice));
      expect(editor.state.scene.name, 'local');
      expect(editor.state.scene.holdDuration, 5);
      editor.undo();
      expect(editor.state.project, same(current));
      editor.redo();
      expect(editor.state.project, same(applied));
    },
  );
  test(
    'appended and selected template cannot be overwritten by old dialog',
    () {
      draft.update(draft.state.scene.copyWith(name: 'old local edit'));
      editor.addScene(
        template: Scene(id: 'template', name: 'new template'),
      );
      final current = editor.state.project;
      expect(draft.apply(), false);
      expect(draft.state.error, sceneSettingsConflict);
      expect(editor.state.project, same(current));
    },
  );
  test('reload of the same scene ID invalidates an old settings session', () {
    draft.update(draft.state.scene.copyWith(name: 'local'));
    editor.load(editor.state.project);
    final current = editor.state.project;
    expect(draft.apply(), false);
    expect(editor.state.project, same(current));
  });
  test(
    'conflicting name and camera changes cannot overwrite current values',
    () {
      final source = editor.state.scene;
      draft.update(source.copyWith(name: 'local'));
      editor.replaceScene(source.copyWith(name: 'external'));
      final current = editor.state.project;
      expect(draft.apply(), false);
      expect(editor.state.project, same(current));
    },
  );
  test('untouched camera field retains externally added effects', () {
    draft.update(draft.state.scene.copyWith(name: 'local'));
    final camera = CameraMove(id: 'external');
    editor.replaceScene(editor.state.scene.copyWith(cameras: [camera]));
    expect(draft.apply(), true);
    expect(editor.state.scene.cameras.single, same(camera));
  });
  test('changed local cameras conflict with changed committed cameras', () {
    draft.update(
      draft.state.scene.copyWith(cameras: [CameraMove(id: 'local')]),
    );
    editor.replaceScene(
      editor.state.scene.copyWith(cameras: [CameraMove(id: 'external')]),
    );
    final current = editor.state.project;
    expect(draft.apply(), false);
    expect(editor.state.project, same(current));
  });
  test(
    'owner disposal rejects late Apply without accessing closed resources',
    () async {
      await editor.close();
      expect(draft.apply(), false);
      expect(draft.state.error, sceneSettingsConflict);
    },
  );
  test(
    'repeated Apply cannot add hold or another history step while route closes',
    () {
      draft.update(draft.state.scene.copyWith(holdDuration: 2));
      final original = editor.state.project;
      expect(draft.apply(), true);
      final applied = editor.state.project;
      expect(draft.state.applied, true);
      expect(draft.apply(), false);
      expect(editor.state.project, same(applied));
      expect(editor.state.scene.holdDuration, 2);
      draft.update(draft.state.scene.copyWith(holdDuration: 9));
      expect(draft.state.scene.holdDuration, 2);
      editor.undo();
      expect(editor.state.project, same(original));
      expect(editor.canUndo, false);
    },
  );
  test('cancel finishes the draft once and rejects later callbacks', () {
    final original = editor.state.project;
    draft.update(draft.state.scene.copyWith(name: 'local'));
    expect(draft.cancel(), true);
    expect(draft.state.finished, true);
    expect(draft.state.applied, false);
    expect(draft.cancel(), false);
    expect(draft.apply(), false);
    draft.update(draft.state.scene.copyWith(name: 'late'));
    expect(draft.state.scene.name, 'local');
    expect(editor.state.project, same(original));
    expect(editor.canUndo, false);
  });

  test('field intentions edit only the local draft until Apply', () {
    final original = editor.state.project;
    draft.rename('Named scene');
    draft.transition(2);
    draft.hold(3);
    expect(draft.state.scene.name, 'Named scene');
    expect(draft.state.scene.transitionOverride, 2);
    expect(draft.state.scene.holdDuration, 3);
    expect(editor.state.project, same(original));
    expect(editor.canUndo, false);
  });

  test(
    'prepared camera rows group Focus and deletion retains other effects',
    () {
      final graphic = Graphic(
        id: 'target',
        svg: '<svg width="10" height="10"><rect width="10" height="10"/></svg>',
      );
      final scene = draft.state.scene.copyWith(graphics: [graphic]);
      final moves = const FocusEffect(
        id: 'focus',
        targetId: 'target',
        start: 1,
      ).compile(scene, ProjectSettings());
      final other = CameraMove(id: 'other', start: 20, end: 22);
      draft.update(scene.copyWith(cameras: [...moves, other]));
      expect(draft.state.cameraEffects.map((e) => e.isFocus), [true, false]);
      expect(draft.state.cameraEffects.first.camera, same(moves.first));
      expect(() => draft.state.cameraEffects.clear(), throwsUnsupportedError);
      draft.removeCamera(moves.first);
      expect(draft.state.scene.cameras.single, same(other));
      expect(draft.state.scene.graphics.single, same(graphic));
      expect(editor.canUndo, false);
    },
  );

  test('nested camera requests reject duplicates and commit only to draft', () {
    final original = editor.state.project;
    final request = draft.beginCameraEdit()!;
    expect(draft.beginCameraEdit(), isNull);
    final camera = CameraMove(id: 'nested');
    expect(
      draft.completeCameraEdit(
        request,
        request.scene.copyWith(cameras: [camera]),
      ),
      true,
    );
    expect(draft.state.scene.cameras.single, same(camera));
    expect(editor.state.project, same(original));
    expect(editor.canUndo, false);
    expect(draft.completeCameraEdit(request, request.scene), false);
    expect(draft.beginCameraEdit(), isNotNull);
  });

  test(
    'intervening draft edits reject a stale camera result and allow retry',
    () {
      final request = draft.beginCameraEdit()!;
      draft.rename('Newer local name');
      expect(
        draft.completeCameraEdit(
          request,
          request.scene.copyWith(cameras: [CameraMove(id: 'stale')]),
        ),
        false,
      );
      expect(draft.state.scene.name, 'Newer local name');
      expect(draft.state.scene.cameras, isEmpty);
      expect(draft.beginCameraEdit(), isNotNull);
    },
  );

  test('cancelled camera callback cannot complete a newer request', () {
    final cancelled = draft.beginCameraEdit()!;
    draft.cancelCameraEdit(cancelled);
    final current = draft.beginCameraEdit()!;
    expect(draft.completeCameraEdit(cancelled, cancelled.scene), false);
    expect(draft.beginCameraEdit(), isNull);
    expect(draft.completeCameraEdit(current, null), false);
    expect(draft.beginCameraEdit(), isNotNull);
  });

  test('finished and closed drafts reject late camera completion', () async {
    final request = draft.beginCameraEdit()!;
    expect(draft.cancel(), true);
    expect(draft.completeCameraEdit(request, request.scene), false);
    expect(draft.beginCameraEdit(), isNull);
    final closed = SceneSettingsCubit(editor);
    final late = closed.beginCameraEdit()!;
    await closed.close();
    expect(closed.completeCameraEdit(late, late.scene), false);
  });

  test(
    'narration completion refreshes display metadata and retains local edits',
    () {
      draft.rename('Local name');
      const voice = AudioClip(name: 'Current narration', data: 'AQ==');
      editor.replaceScene(editor.state.scene.copyWith(voiceover: voice));
      draft.narrationEdited();
      expect(draft.state.narrationName, voice.name);
      expect(draft.state.scene.name, 'Local name');
      expect(editor.state.scene.name, isNot('Local name'));
      editor.replaceScene(editor.state.scene.copyWith(clearVoice: true));
      draft.hold(2);
      expect(draft.state.narrationName, isNull);
    },
  );
}
