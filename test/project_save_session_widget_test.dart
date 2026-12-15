import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/project_files/presentation/project_save/project_save_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';

import 'library_sidebar_workflow_test.dart' show LibrarySidebarFixture;
import 'support/async_test_driver.dart';

void main() {
  setUpAll(LibrarySidebarFixture.fonts);
  testWidgets(
    'save completion cannot mark or remember a replacement document',
    (tester) async {
      final fixture = await LibrarySidebarFixture.open(tester);
      final dynamic window = fixture.window;
      final ProjectSaveCubit saves = window.projectSave as ProjectSaveCubit;
      final original = fixture.editor.state.project;
      final replacement = DoodleProject(title: 'Replacement document');
      saves.attach(path: '/A.mbsketch', contents: original.encode());
      const channel = MethodChannel('miguelruivo.flutter.plugins.filepicker');
      var switched = false;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) async {
        expect(call.method, 'updateProject');
        // Change the document before the native write future resolves. This
        // tests a stale completion without relying on stream/microtask order.
        switched = true;
        fixture.editor.load(replacement);
        saves.attach(path: '/B.mbsketch', contents: replacement.encode());
        return null;
      });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );
      final Future<bool> operation = window.save();
      expect(await pumpPendingOperation(tester, operation), false);
      expect(switched, true);
      expect(fixture.editor.state.project, same(replacement));
      expect(fixture.editor.dirty, false);
      expect(saves.state.path, '/B.mbsketch');
      expect(
        await window.store.prefs.getString(
          'mbsketch.project.path.${original.id}',
        ),
        isNull,
      );
      expect(find.text('Project updated'), findsNothing);
      expect(find.text('Saving project…'), findsNothing);
      expect(tester.takeException(), isNull);
    },
    skip: !Platform.isMacOS,
  );
}
