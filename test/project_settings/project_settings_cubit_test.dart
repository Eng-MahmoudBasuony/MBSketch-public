import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/project_settings/presentation/project_settings/project_settings_cubit.dart';
import 'package:mbsketch/features/project_settings/domain/project_settings_draft.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ArtworkStore art;
  late EditorCubit editor;
  late ProjectSettingsCubit draft;
  setUp(() {
    art = ArtworkStore();
    editor = EditorCubit(
      art,
      project: DoodleProject(
        sourceJson: const {'Opaque': 'retained'},
        settings: const ProjectSettings(
          sourceJson: {'UnknownSetting': 'retained'},
          customHand: 'approved',
        ),
        scenes: [
          Scene(
            graphics: [
              Graphic(text: 'العربية hosted', delay: .7, duration: 2.3),
            ],
          ),
        ],
        music: const AudioClip(name: 'approved music', data: 'bytes'),
      ),
    );
    draft = ProjectSettingsCubit(editor);
  });
  tearDown(() async {
    await draft.close();
    await editor.close();
    await art.dispose();
  });
  test(
    'custom hand selection coalesces and stays temporary until apply',
    () async {
      final pending = Completer<Uint8List?>();
      var selections = 0;
      Future<Uint8List?> select() {
        selections++;
        return pending.future;
      }

      final first = draft.importCustomHand(select);
      await draft.importCustomHand(select);
      expect(selections, 1);
      pending.complete(Uint8List.fromList([1, 2, 3]));
      await first;
      expect(draft.state.settings.customHand, 'AQID');
      expect(editor.state.project.settings.customHand, 'approved');
      expect(editor.canUndo, isFalse);
      expect(draft.apply(), isTrue);
      expect(editor.state.project.settings.customHand, 'AQID');
      editor.undo();
      expect(editor.state.project.settings.customHand, 'approved');
    },
  );
  test(
    'custom hand ignores stale selection and supports retry after failure',
    () async {
      final pending = Completer<Uint8List?>();
      final first = draft.importCustomHand(() => pending.future);
      draft.settings(draft.state.settings.copyWith(customHand: 'newer'));
      pending.complete(Uint8List.fromList([1]));
      await first;
      expect(draft.state.settings.customHand, 'newer');
      await expectLater(
        draft.importCustomHand(() async => throw StateError('read failed')),
        throwsStateError,
      );
      await draft.importCustomHand(() async => Uint8List.fromList([2]));
      expect(draft.state.settings.customHand, 'Ag==');
    },
  );
  test('custom hand ignores closed session and replaced document', () async {
    final pending = Completer<Uint8List?>();
    final first = draft.importCustomHand(() => pending.future);
    editor.load(draft.source);
    pending.complete(Uint8List.fromList([1]));
    await first;
    expect(draft.state.settings.customHand, 'approved');
    await draft.close();
    draft = ProjectSettingsCubit(editor);
    final late = Completer<Uint8List?>();
    final operation = draft.importCustomHand(() => late.future);
    await draft.close();
    late.complete(Uint8List.fromList([2]));
    await operation;
    expect(draft.state.settings.customHand, 'approved');
  });
  test('cancel is a temporary draft; unrelated editor edits survive', () {
    final initial = editor.state.project;
    draft.title('new');
    draft.preset(CanvasFormat.portrait.preset);
    draft.settings(draft.state.settings.copyWith(strokeColor: 0xff1e88e5));
    expect(identical(editor.state.project, initial), isTrue);
    expect(editor.canUndo, isFalse);
  });
  test(
    'save merges unrelated scene changes and one Undo retains approved data',
    () {
      final initial = editor.state.project;
      final changedScene = editor.state.scene.copyWith(
        name: 'concurrent scene edit',
      );
      editor.replaceScene(changedScene);
      final beforeSave = editor.state.project;
      draft.title('new title');
      draft.preset(CanvasFormat.portrait.preset);
      expect(draft.apply(), isTrue);
      expect(editor.state.project.scenes.single, same(changedScene));
      expect(editor.state.project.id, initial.id);
      expect(editor.state.project.sourceJson, initial.sourceJson);
      expect(
        editor.state.project.settings.sourceJson,
        initial.settings.sourceJson,
      );
      expect(
        editor.state.scene.graphics.single.toJson(),
        initial.scenes.single.graphics.single.toJson(),
      );
      expect(editor.state.project.music, same(initial.music));
      final applied = editor.state.project;
      editor.undo();
      expect(editor.state.project, same(beforeSave));
      editor.redo();
      expect(editor.state.project, same(applied));
    },
  );
  test('no-op has no history; invalid raw fields cannot be hidden by changing tabs', () {
    expect(draft.apply(), isTrue);
    expect(editor.canUndo, isFalse);
    draft.dimensions(width: '1919');
    expect(draft.state.settings.outputSize.width, 1920);
    draft.select(ProjectSettingsSection.brand);
    expect(draft.apply(), isFalse);
    expect(editor.canUndo, isFalse);
    expect(draft.state.section, ProjectSettingsSection.video);
    draft.dimensions(width: '1920');
    expect(draft.apply(), isTrue);
    expect(editor.canUndo, isFalse);
  });
  test('alpha/rate validation and orientation preserve coordinates', () {
    draft.preset(VideoPreset.all[1]);
    expect(draft.state.settings.size, const ProjectSettings().size);
    draft.timecode('00:00:00:29');
    draft.settings(draft.state.settings.copyWith(videoRate: VideoRate.film));
    expect(draft.apply(), isFalse);
    draft.timecode('00:00:00:00');
    draft.settings(
      draft.state.settings.copyWith(
        boardBackground: BoardBackground.transparent,
        movCodec: MovCodec.standard,
      ),
    );
    expect(draft.apply(), isFalse);
    draft.settings(draft.state.settings.copyWith(movCodec: MovCodec.alpha));
    expect(draft.apply(), isTrue);
  });
  test('stale settings and reload of same ID are rejected', () {
    editor.change(
      editor.state.project.copyWith(
        settings: editor.state.project.settings.copyWith(hand: 2),
      ),
    );
    draft.title('old session');
    expect(draft.apply(), isFalse);
    expect(editor.state.project.settings.hand, 2);
    editor.load(draft.source);
    expect(draft.apply(), isFalse);
  });
  test(
    'restore preserves source fields, approved custom hand, title and music',
    () {
      draft.title('edited title');
      draft.settings(draft.state.settings.copyWith(hand: 3));
      draft.restoreDefaults();
      expect(draft.state.title, 'edited title');
      expect(draft.state.settings.customHand, 'approved');
      expect(draft.state.settings.sourceJson['UnknownSetting'], 'retained');
      expect(draft.state.music, same(editor.state.project.music));
    },
  );
  test(
    'music draft removal and all other settings commit in one history step',
    () {
      final source = editor.state.project;
      draft.music(null);
      draft.title('music removed');
      expect(editor.state.project.music, same(source.music));
      expect(draft.apply(), isTrue);
      expect(editor.state.project.music, isNull);
      editor.undo();
      expect(editor.state.project, same(source));
      editor.redo();
      expect(editor.state.project.music, isNull);
    },
  );
}
