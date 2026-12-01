import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/application/editor_cubit.dart';
import 'package:mbsketch/features/scene_settings/presentation/scene_settings/scene_settings_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';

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
}
