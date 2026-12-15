import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/library/domain/sessions/library_cubit.dart';
import 'package:mbsketch/core/document/domain/library_repository.dart';
import 'package:mbsketch/core/document/domain/project.dart';

class MemoryLibrary implements LibraryRepository {
  List<Graphic> graphics = [];
  List<Scene> scenes = [];
  bool fail = false;
  @override
  Future<List<Graphic>> library() async => graphics;
  @override
  Future<List<Scene>> templates() async => scenes;
  @override
  Future<void> saveLibrary(List<Graphic> values) async {
    await Future<void>.delayed(Duration.zero);
    if (fail) throw StateError('Disk full');
    graphics = values;
  }

  @override
  Future<void> saveTemplates(List<Scene> values) async => scenes = values;
}

void main() {
  test(
    'rapid edits serialize without losing items and expose immutable state',
    () async {
      final repository = MemoryLibrary(), cubit = LibraryCubit(MemoryLibrary());
      final first = Graphic(name: 'first'), second = Graphic(name: 'second');
      await Future.wait([cubit.addGraphic(first), cubit.addGraphic(second)]);
      expect(cubit.state.graphics.map((g) => g.name), ['first', 'second']);
      expect(() => cubit.state.graphics.clear(), throwsUnsupportedError);
      await cubit.removeGraphic(first.id);
      expect(cubit.state.graphics.single.id, second.id);
      expect(repository.graphics, isEmpty);
      await cubit.close();
    },
  );
  test('failed persistence preserves state and queue can recover', () async {
    final repository = MemoryLibrary();
    final cubit = LibraryCubit(repository);
    final first = Graphic(name: 'preserved');
    await cubit.addGraphic(first);
    repository.fail = true;
    await expectLater(cubit.removeGraphic(first.id), throwsStateError);
    expect(cubit.state.graphics.single.id, first.id);
    expect(cubit.state.busy, false);
    repository.fail = false;
    await cubit.renameGraphic(first.id, 'renamed');
    expect(repository.graphics.single.name, 'renamed');
    await cubit.close();
  });
  test('saved templates get independent identity and survive reload', () async {
    final repository = MemoryLibrary();
    final cubit = LibraryCubit(repository);
    final scene = Scene(name: 'source');
    await cubit.addTemplate(scene);
    expect(cubit.state.templates.single.id, isNot(scene.id));
    final restored = LibraryCubit(repository);
    await restored.load();
    expect(restored.state.templates.single.name, 'source');
    await cubit.close();
    await restored.close();
  });
  test(
    'renaming preserves artwork and template content through reload',
    () async {
      final repository = MemoryLibrary();
      final cubit = LibraryCubit(repository);
      final graphic = Graphic(name: 'Old', svg: '<svg/>', duration: 2);
      await cubit.addGraphic(graphic);
      await cubit.addTemplate(Scene(name: 'Old template', graphics: [graphic]));
      final templateId = cubit.state.templates.single.id;
      await Future.wait([
        cubit.renameGraphic(graphic.id, 'New'),
        cubit.renameTemplate(templateId, 'New template'),
      ]);
      final restored = LibraryCubit(repository);
      await restored.load();
      expect(restored.state.graphics.single.id, graphic.id);
      expect(restored.state.graphics.single.svg, graphic.svg);
      expect(restored.state.graphics.single.name, 'New');
      expect(restored.state.templates.single.name, 'New template');
      expect(restored.state.templates.single.graphics.single.duration, 2);
      expect(restored.state.templates.single.graphics.single.name, 'Old');
      await cubit.close();
      await restored.close();
    },
  );

  test('cleanup removes invalid entries atomically and reports them', () async {
    final repository = MemoryLibrary();
    final cubit = LibraryCubit(repository);
    final valid = Graphic(name: 'valid', svg: '<svg/>');
    final invalid = Graphic(name: 'invalid', svg: '<broken>');
    await cubit.addGraphics([valid, invalid]);

    final result = await cubit.cleanupInvalidGraphics(
      (graphic) async => graphic.id == valid.id,
    );

    expect(result.removed.map((g) => g.id), [invalid.id]);
    expect(cubit.state.graphics.map((g) => g.id), [valid.id]);
    expect(repository.graphics.map((g) => g.id), [valid.id]);
    expect(() => result.removed.clear(), throwsUnsupportedError);
    await cubit.close();
  });

  test('cleanup storage failure keeps every library entry', () async {
    final repository = MemoryLibrary();
    final cubit = LibraryCubit(repository);
    final valid = Graphic(name: 'valid', svg: '<svg/>');
    final invalid = Graphic(name: 'invalid', svg: '<broken>');
    await cubit.addGraphics([valid, invalid]);
    repository.fail = true;

    await expectLater(
      cubit.cleanupInvalidGraphics((graphic) async => graphic.id == valid.id),
      throwsStateError,
    );

    expect(cubit.state.graphics.map((g) => g.id), [valid.id, invalid.id]);
    expect(repository.graphics.map((g) => g.id), [valid.id, invalid.id]);
    await cubit.close();
  });
}
