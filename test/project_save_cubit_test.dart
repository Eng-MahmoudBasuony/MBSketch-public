import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/project_files/presentation/project_save/project_save_cubit.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';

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
  for (final updateExisting in [false, true]) {
    test(
      'detaching rejects delayed ${updateExisting ? 'update' : 'save-as'} completion',
      () async {
        final gate = Completer<void>();
        final cubit = ProjectSaveCubit(
          saveNew: (_, _) async {
            await gate.future;
            return (saved: true, path: '/A');
          },
          update: (_, _, _) => gate.future,
        );
        addTearDown(cubit.close);
        if (updateExisting) cubit.attach(path: '/A', contents: 'old A');
        final pending = cubit.save(DoodleProject());
        cubit.attach(path: '/B', contents: 'B');
        gate.complete();
        expect(await pending, false);
        expect(cubit.state.path, '/B');
        expect(cubit.state.contents, 'B');
        expect(cubit.state.saving, false);
      },
    );
  }
  test(
    'late save success and failure never emit into a closed session',
    () async {
      for (final fail in [false, true]) {
        final gate = Completer<void>();
        final error = StateError('storage unavailable');
        final cubit = ProjectSaveCubit(
          saveNew: (_, _) async {
            await gate.future;
            return (saved: true, path: '/saved');
          },
          update: (_, _, _) async {},
        );
        final pending = cubit.save(DoodleProject());
        final expectation = fail
            ? expectLater(pending, throwsA(same(error)))
            : null;
        await cubit.close();
        if (fail) {
          gate.completeError(error);
        } else {
          gate.complete();
        }
        if (fail) {
          await expectation;
        } else {
          expect(await pending, false);
        }
        expect(await cubit.save(DoodleProject()), false);
      }
    },
  );
  test('a stale save failure preserves a newly attached active save', () async {
    final first = Completer<void>(), second = Completer<void>();
    var calls = 0;
    final cubit = ProjectSaveCubit(
      saveNew: (_, _) async {
        await (++calls == 1 ? first.future : second.future);
        return (saved: true, path: '/new');
      },
      update: (_, _, _) async {},
    );
    addTearDown(cubit.close);
    final old = cubit.save(DoodleProject());
    final error = StateError('old failed');
    final failed = expectLater(old, throwsA(same(error)));
    cubit.attach();
    final current = cubit.save(DoodleProject());
    first.completeError(error);
    await failed;
    expect(cubit.state.saving, true);
    second.complete();
    expect(await current, true);
    expect(cubit.state.path, '/new');
  });
  test(
    'save receipt retains its destination and becomes stale after attach',
    () async {
      final cubit = ProjectSaveCubit(
        saveNew: (_, _) async => (saved: true, path: '/A.mbsketch'),
        update: (_, _, _) async {},
      );
      addTearDown(cubit.close);
      final receipt = await cubit.saveWithReceipt(DoodleProject());
      expect(receipt.saved, true);
      expect(cubit.isCurrent(receipt), true);
      cubit.attach(path: '/B.mbsketch', contents: 'B');
      expect(receipt.path, '/A.mbsketch');
      expect(cubit.isCurrent(receipt), false);
      expect(cubit.state.path, '/B.mbsketch');
    },
  );
  test('a newer save invalidates prior receipt without changing its committed path', () async {
    final cubit = ProjectSaveCubit(
      saveNew: (_, _) async => (saved: true, path: '/A.mbsketch'),
      update: (_, _, _) async {},
    );
    addTearDown(cubit.close);
    final a = await cubit.saveWithReceipt(DoodleProject());
    final b = await cubit.saveWithReceipt(DoodleProject(), asCopy: true);
    expect(cubit.isCurrent(a), false);
    expect(cubit.isCurrent(b), true);
    expect(b.operation, greaterThan(a.operation));
  });
}
