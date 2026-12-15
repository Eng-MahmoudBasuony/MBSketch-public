import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('direct model constructors snapshot nested caller metadata', () {
    final values = <String, dynamic>{
      'FutureField': {
        'rows': [
          1,
          {'name': 'approved'},
        ],
      },
    };
    final graphic = Graphic(sourceJson: values);
    final camera = CameraMove(sourceJson: values);
    final scene = Scene(sourceJson: values);
    final project = DoodleProject(sourceJson: values);
    values['FutureField']['rows'][1]['name'] = 'changed outside the model';
    values['another'] = true;
    for (final metadata in [
      graphic.sourceJson,
      camera.sourceJson,
      scene.sourceJson,
      project.sourceJson,
    ]) {
      expect(metadata['FutureField']['rows'][1]['name'], 'approved');
      expect(metadata.containsKey('another'), isFalse);
      expect(() => metadata['another'] = false, throwsUnsupportedError);
      expect(
        () => metadata['FutureField']['rows'].add(2),
        throwsUnsupportedError,
      );
      expect(
        () => metadata['FutureField']['rows'][1]['name'] = 'changed',
        throwsUnsupportedError,
      );
    }
    final restored = DoodleProject.decode(project.encode());
    expect(
      restored.sourceJson['FutureField'],
      project.sourceJson['FutureField'],
    );
  });

  test('copyWith and augmented metadata reuse already frozen descendants', () {
    final metadata = freezeSource({
      'nested': [
        {'future': true},
      ],
    });
    expect(freezeSource(metadata), same(metadata));
    final graphic = Graphic(sourceJson: metadata);
    final scene = Scene(sourceJson: metadata, graphics: [graphic]);
    final project = DoodleProject(sourceJson: metadata, scenes: [scene]);
    expect(graphic.copyWith(name: 'renamed').sourceJson, same(metadata));
    expect(scene.copyWith(name: 'renamed').sourceJson, same(metadata));
    expect(project.copyWith(title: 'renamed').sourceJson, same(metadata));
    expect(CameraMove(sourceJson: metadata).sourceJson, same(metadata));
    final augmented = freezeSource({...metadata, 'new field': 3});
    expect(augmented['nested'], same(metadata['nested']));
    expect(augmented['new field'], 3);
    expect(graphic.toJson()['nested'], same(metadata['nested']));
  });

  test('non-const settings copies snapshot metadata while const defaults remain compatible', () {
    const defaults = ProjectSettings();
    expect(defaults.copyWith().toJson(), defaults.toJson());
    final metadata = <String, dynamic>{
      'unknown': {'value': 'saved'},
    };
    final copy = ProjectSettings(sourceJson: metadata).copyWith(strokeWidth: 3);
    metadata['unknown']['value'] = 'external change';
    expect(copy.sourceJson['unknown']['value'], 'saved');
    expect(copy.copyWith(strokeWidth: 4).sourceJson, same(copy.sourceJson));
  });

  test('committed projects snapshot settings metadata without replacing safe settings', () {
    const defaults = ProjectSettings(hand: 4);
    expect(DoodleProject(settings: defaults).settings, same(defaults));
    final metadata = <String, dynamic>{
      'FutureSettings': {'enabled': true},
    };
    final input = ProjectSettings(sourceJson: metadata, strokeWidth: 7);
    final committed = DoodleProject(settings: input);
    metadata['FutureSettings']['enabled'] = false;
    expect(committed.settings.strokeWidth, 7);
    expect(committed.settings.sourceJson['FutureSettings']['enabled'], isTrue);
    expect(
      committed.copyWith(title: 'new title').settings,
      same(committed.settings),
    );
    expect(
      () => committed.settings.sourceJson['FutureSettings']['enabled'] = false,
      throwsUnsupportedError,
    );
    final restored = DoodleProject.decode(committed.encode());
    expect(restored.settings.sourceJson['FutureSettings']['enabled'], isTrue);
    final empty = <String, dynamic>{};
    final initiallyEmpty = DoodleProject(
      settings: ProjectSettings(sourceJson: empty),
    );
    empty['late mutation'] = true;
    expect(initiallyEmpty.settings.sourceJson, isEmpty);
  });

  test(
    'caller metadata cannot mutate saved identity or undo snapshots',
    () async {
      final metadata = <String, dynamic>{
        'FutureField': {'approved': true},
      };
      final store = ArtworkStore();
      final original = DoodleProject(
        title: 'Saved',
        sourceJson: metadata,
        settings: ProjectSettings(hand: 4, sourceJson: metadata),
        scenes: [
          Scene(
            graphics: [
              Graphic(sourceJson: metadata, svg: '<svg width="1" height="1"/>'),
            ],
          ),
        ],
      );
      final editor = EditorCubit(store, project: original);
      try {
        await editor.rebuild();
        editor.saved();
        final encoded = original.encode();
        metadata['FutureField']['approved'] = false;
        expect(editor.dirty, isFalse);
        expect(editor.state.project.encode(), encoded);
        expect(
          editor.state.project.settings.sourceJson['FutureField']['approved'],
          isTrue,
        );
        editor.change(original.copyWith(title: 'Edited'));
        await editor.rebuild();
        editor.undo();
        await editor.rebuild();
        expect(editor.state.project, same(original));
        expect(editor.state.project.encode(), encoded);
        expect(
          editor
              .state
              .project
              .scenes
              .single
              .graphics
              .single
              .sourceJson['FutureField']['approved'],
          isTrue,
        );
      } finally {
        await editor.close();
        await store.dispose();
      }
    },
  );
}
