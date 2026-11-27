import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/application/project_save_cubit.dart';
import 'package:mbsketch/application/editor_cubit.dart';
import 'package:mbsketch/domain/project.dart';
import 'package:mbsketch/engine/artwork.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'first save, update, and save a new copy retain project data and identity',
    () async {
      final original = DoodleProject(title: 'درس عربي English');
      final edited = original.copyWith(title: 'Edited درس');
      var picks = 0;
      final files = <String, String>{};
      final cubit = ProjectSaveCubit(
        saveNew: (p, contents) async {
          final path = '/projects/${++picks}.mbsketch';
          files[path] = contents;
          return (saved: true, path: path);
        },
        update: (path, expected, contents) async {
          expect(files[path], expected);
          files[path] = contents;
        },
      );
      addTearDown(cubit.close);
      expect(cubit.state.canUpdate, false);
      expect(await cubit.save(original), true);
      expect(cubit.state.canUpdate, true);
      expect(await cubit.save(edited), true);
      expect(picks, 1);
      expect(DoodleProject.decode(files.values.single).id, original.id);
      expect(await cubit.save(original, asCopy: true), true);
      expect(picks, 2);
      expect(files['/projects/1.mbsketch'], edited.encode());
      expect(files['/projects/2.mbsketch'], original.encode());
      expect(cubit.state.path, '/projects/2.mbsketch');
    },
  );

  test('reopened file updates exact original contents; detached projects never overwrite it', () async {
    final project = DoodleProject();
    var picks = 0, updates = 0;
    final cubit = ProjectSaveCubit(
      saveNew: (_, _) async {
        picks++;
        return (saved: false, path: null);
      },
      update: (path, expected, contents) async {
        updates++;
        expect(path, '/existing.mbsketch');
        expect(expected, 'original file formatting');
        expect(contents, project.encode());
      },
    );
    addTearDown(cubit.close);
    cubit.attach(
      path: '/existing.mbsketch',
      contents: 'original file formatting',
    );
    expect(await cubit.save(project), true);
    cubit.attach(); // New, recovered, legacy imports, or cached recent snapshots.
    expect(await cubit.save(project), false);
    expect(updates, 1);
    expect(picks, 1);
  });

  test(
    'cancel and failures retain the original destination and allow retry',
    () async {
      final cubit = ProjectSaveCubit(
        saveNew: (_, _) async => (saved: false, path: null),
        update: (_, _, _) async => throw StateError('disk unavailable'),
      );
      addTearDown(cubit.close);
      cubit.attach(path: '/original.mbsketch', contents: 'old');
      expect(await cubit.save(DoodleProject(), asCopy: true), false);
      expect(cubit.state.path, '/original.mbsketch');
      await expectLater(cubit.save(DoodleProject()), throwsStateError);
      expect(cubit.state.path, '/original.mbsketch');
      expect(cubit.state.contents, 'old');
      expect(cubit.state.saving, false);
    },
  );

  test('duplicate save is blocked while an update is in flight', () async {
    final done = Completer<void>();
    var calls = 0;
    final cubit = ProjectSaveCubit(
      saveNew: (_, _) async => (saved: false, path: null),
      update: (_, _, _) {
        calls++;
        return done.future;
      },
    );
    addTearDown(cubit.close);
    cubit.attach(path: '/original.mbsketch', contents: 'old');
    final first = cubit.save(DoodleProject());
    expect(cubit.state.saving, true);
    expect(await cubit.save(DoodleProject(), asCopy: true), false);
    done.complete();
    expect(await first, true);
    expect(calls, 1);
  });

  test(
    'edits made during save remain dirty, preserving undo and saved snapshot',
    () async {
      final art = ArtworkStore();
      final first = DoodleProject(title: 'before');
      final editor = EditorCubit(art, project: first);
      editor.saved();
      expect(editor.dirty, false);
      final later = first.copyWith(title: 'after');
      editor.change(later);
      editor.saved(first);
      expect(editor.dirty, true);
      expect(editor.canUndo, true);
      editor.undo();
      expect(editor.dirty, false);
      await editor.close();
      art.dispose();
    },
  );

  test('web downloads never acquire a local overwrite target', () async {
    var picks = 0;
    final cubit = ProjectSaveCubit(
      saveNew: (_, _) async {
        picks++;
        return (saved: true, path: null);
      },
      update: (_, _, _) async => fail('must not update'),
    );
    addTearDown(cubit.close);
    await cubit.save(DoodleProject());
    await cubit.save(DoodleProject());
    expect(cubit.state.canUpdate, false);
    expect(picks, 2);
  });
}
