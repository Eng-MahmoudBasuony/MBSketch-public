import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/project_files/application/recovery_save_debounce.dart';
import 'package:mbsketch/core/document/domain/project.dart';

void main() {
  testWidgets(
    'unlaunched emissions do not seed identity; same identity keeps deadline',
    (tester) async {
      final writes = <DoodleProject>[];
      final save = RecoverySaveDebounce(
        save: (p) async {
          writes.add(p);
        },
        onError: (e) => fail('$e'),
      );
      addTearDown(save.close);
      final project = DoodleProject();
      save.observe(project, launched: false);
      await tester.pump(const Duration(seconds: 3));
      expect(writes, isEmpty);
      save.observe(project, launched: true);
      await tester.pump(const Duration(seconds: 1));
      save.observe(project, launched: true);
      save.observe(project.copyWith(title: 'unlaunched'), launched: false);
      await tester.pump(const Duration(seconds: 1));
      expect(writes.single, same(project));
    },
  );
  testWidgets(
    'latest eligible snapshot debounces and close cancels pending only',
    (tester) async {
      final writes = <DoodleProject>[];
      final save = RecoverySaveDebounce(
        save: (p) async {
          writes.add(p);
        },
        onError: (e) => fail('$e'),
      );
      addTearDown(save.close);
      final first = DoodleProject();
      final second = DoodleProject();
      save.observe(first, launched: true);
      await tester.pump(const Duration(seconds: 1));
      save.observe(second, launched: true);
      await tester.pump(const Duration(milliseconds: 1999));
      expect(writes, isEmpty);
      await tester.pump(const Duration(milliseconds: 1));
      expect(writes.single, same(second));
      save.observe(first, launched: true);
      save.close();
      save.close();
      save.observe(second, launched: true);
      await tester.pump(const Duration(seconds: 3));
      expect(writes, hasLength(1));
    },
  );
  testWidgets(
    'eligible writes are ordered and failure callbacks continue after close',
    (tester) async {
      final pending = <Completer<void>>[];
      final errors = <Object>[];
      final save = RecoverySaveDebounce(
        save: (p) {
          final gate = Completer<void>();
          pending.add(gate);
          return gate.future;
        },
        onError: errors.add,
      );
      addTearDown(save.close);
      save.observe(DoodleProject(), launched: true);
      await tester.pump(const Duration(seconds: 2));
      save.observe(DoodleProject(), launched: true);
      await tester.pump(const Duration(seconds: 2));
      expect(pending, hasLength(1));
      save.close();
      final error = StateError('storage failed');
      pending[0].completeError(error);
      await tester.pump();
      expect(errors.single, same(error));
      expect(pending, hasLength(2));
      pending[1].complete();
      await tester.pump();
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('slow old recovery cannot overwrite a newer snapshot', (
    tester,
  ) async {
    final pending = <Completer<void>>[];
    String? persisted;
    final save = RecoverySaveDebounce(
      save: (project) async {
        final gate = Completer<void>();
        pending.add(gate);
        await gate.future;
        persisted = project.title;
      },
      onError: (e) => fail('$e'),
    );
    addTearDown(save.close);
    save.observe(DoodleProject(title: 'old'), launched: true);
    await tester.pump(const Duration(seconds: 2));
    save.observe(DoodleProject(title: 'new'), launched: true);
    await tester.pump(const Duration(seconds: 2));
    expect(pending, hasLength(1));
    pending[0].complete();
    await tester.pump();
    expect(persisted, 'old');
    expect(pending, hasLength(2));
    pending[1].complete();
    await tester.pump();
    expect(persisted, 'new');
  });
  testWidgets('synchronous storage failure does not poison subsequent writes', (
    tester,
  ) async {
    var calls = 0;
    final errors = <Object>[];
    final save = RecoverySaveDebounce(
      save: (_) {
        if (++calls == 1) throw StateError('synchronous storage failure');
        return Future.value();
      },
      onError: errors.add,
    );
    addTearDown(save.close);
    save.observe(DoodleProject(), launched: true);
    await tester.pump(const Duration(seconds: 2));
    save.observe(DoodleProject(), launched: true);
    await tester.pump(const Duration(seconds: 2));
    expect(calls, 2);
    expect(errors, hasLength(1));
  });
  testWidgets(
    'slow recovery retains only the newest eligible waiting snapshot',
    (tester) async {
      final pending = <Completer<void>>[];
      final titles = <String>[];
      final save = RecoverySaveDebounce(
        save: (project) {
          titles.add(project.title);
          final gate = Completer<void>();
          pending.add(gate);
          return gate.future;
        },
        onError: (e) => fail('$e'),
      );
      addTearDown(save.close);
      for (final title in ['first', 'superseded', 'latest']) {
        save.observe(DoodleProject(title: title), launched: true);
        await tester.pump(const Duration(seconds: 2));
      }
      expect(titles, ['first']);
      save.close();
      pending[0].complete();
      await tester.pump();
      expect(titles, ['first', 'latest']);
      pending[1].complete();
      await tester.pump();
    },
  );
}
