import '../support/async_test_driver.dart';

import 'dart:ui' show AppExitResponse;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/app/lifecycle/app_exit_review.dart';
import 'package:mbsketch/features/video_annotation/presentation/workspace/video_workspace_files.dart';
import 'package:mbsketch/features/video_annotation/presentation/workspace/video_workspace_import_cubit.dart';
import 'package:mbsketch/features/video_annotation/presentation/workspace/video_workspace_exit_guard.dart';

import 'video_workspace_files_test.dart' show FileAccess, readyFiles;

void main() {
  testWidgets(
    'hosted exit uses one listener and reviews video before primary',
    (tester) async {
      late VideoWorkspaceImportCubit importer;
      late VideoWorkspaceFiles files;
      await tester.runAsync(() async {
        (importer, files, _) = await readyFiles(fileAccess: FileAccess());
      });
      var primaryCalls = 0;
      final review = AppExitReview(
        primary: () async {
          primaryCalls++;
          return true;
        },
      );
      final listener = AppLifecycleListener(
        onExitRequested: () async => await review.request()
            ? AppExitResponse.exit
            : AppExitResponse.cancel,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: VideoWorkspaceExitGuard(
            files: files,
            registerAppExit: review.registerWorkspace,
            child: const Scaffold(body: Text('Workspace')),
          ),
        ),
      );
      final cancel = tester.binding.handleRequestAppExit();
      await tester.pumpAndSettle();
      expect(find.text('Unsaved changes'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(await cancel, AppExitResponse.cancel);
      expect(primaryCalls, 0);
      final discard = tester.binding.handleRequestAppExit();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();
      expect(await discard, AppExitResponse.exit);
      expect(primaryCalls, 1);
      expect(find.text('Workspace'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      expect(await review.request(), isTrue);
      expect(primaryCalls, 2);
      listener.dispose();
      review.close();
      await disposeWidgetFixture(
        tester,
        () => Future.wait([files.close(), importer.close()]),
      );
    },
  );
  for (final direction in TextDirection.values) {
    testWidgets(
      'cancel preserves document; discard exits without saving in $direction',
      (tester) async {
        late VideoWorkspaceImportCubit importer;
        late VideoWorkspaceFiles files;
        final access = FileAccess();
        await tester.runAsync(() async {
          (importer, files, _) = await readyFiles(fileAccess: access);
        });
        final navigator = GlobalKey<NavigatorState>();
        await tester.pumpWidget(
          MaterialApp(
            navigatorKey: navigator,
            home: const Scaffold(body: Text('Home')),
          ),
        );
        navigator.currentState!.push(
          MaterialPageRoute<void>(
            builder: (_) => Directionality(
              textDirection: direction,
              child: VideoWorkspaceExitGuard(
                files: files,
                child: const Scaffold(body: Text('Workspace')),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final original = importer.state.workspace!.document.state.document;
        navigator.currentState!.maybePop();
        await tester.pumpAndSettle();
        expect(find.text('Unsaved changes'), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(find.text('Workspace'), findsOneWidget);
        expect(
          importer.state.workspace!.document.state.document,
          same(original),
        );
        expect(access.file, isNull);
        navigator.currentState!.maybePop();
        await tester.pumpAndSettle();
        await tester.tap(find.text('Discard'));
        await tester.pumpAndSettle();
        expect(find.text('Home'), findsOneWidget);
        expect(find.text('Workspace'), findsNothing);
        expect(access.file, isNull);
        await tester.pumpWidget(const SizedBox());
        await disposeWidgetFixture(
          tester,
          () => Future.wait([files.close(), importer.close()]),
        );
      },
    );
  }

  testWidgets(
    'application quit cancellation preserves route; busy work blocks quit',
    (tester) async {
      late VideoWorkspaceImportCubit importer;
      late VideoWorkspaceFiles files;
      await tester.runAsync(() async {
        (importer, files, _) = await readyFiles(fileAccess: FileAccess());
      });
      var busy = true;
      await tester.pumpWidget(
        MaterialApp(
          home: VideoWorkspaceExitGuard(
            files: files,
            operationBusy: () => busy,
            child: const Scaffold(body: Text('Workspace')),
          ),
        ),
      );
      expect(
        await tester.binding.handleRequestAppExit(),
        AppExitResponse.cancel,
      );
      expect(find.text('Unsaved changes'), findsNothing);
      busy = false;
      final cancellation = tester.binding.handleRequestAppExit();
      await tester.pumpAndSettle();
      expect(find.text('Unsaved changes'), findsOneWidget);
      // A second quit must not open another modal or discard a pending choice.
      expect(
        await tester.binding.handleRequestAppExit(),
        AppExitResponse.cancel,
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(await cancellation, AppExitResponse.cancel);
      expect(find.text('Workspace'), findsOneWidget);
      expect(files.state.save!.hasUnsavedChanges, isTrue);
      final delayedDiscard = tester.binding.handleRequestAppExit();
      await tester.pumpAndSettle();
      busy = true;
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();
      expect(await delayedDiscard, AppExitResponse.cancel);
      expect(files.state.save!.hasUnsavedChanges, isTrue);
      expect(find.text('Workspace'), findsOneWidget);
      busy = false;
      final discard = tester.binding.handleRequestAppExit();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();
      expect(await discard, AppExitResponse.exit);
      expect(
        find.text('Workspace'),
        findsOneWidget,
        reason: 'application response must not pop only one route',
      );
      await tester.pumpWidget(const SizedBox());
      await disposeWidgetFixture(
        tester,
        () => Future.wait([files.close(), importer.close()]),
      );
      expect(
        await tester.binding.handleRequestAppExit(),
        AppExitResponse.exit,
        reason: 'disposed guards must not retain an exit observer',
      );
    },
  );
  testWidgets('clean route checks busy work at exit without a rebuild', (
    tester,
  ) async {
    late VideoWorkspaceImportCubit importer;
    late VideoWorkspaceFiles files;
    late FileAccess access;
    await tester.runAsync(() async {
      access = FileAccess();
      (importer, files, _) = await readyFiles(fileAccess: access);
      access.written.complete('saved-digest');
      expect(await files.state.save!.save('/saved.mbsketch-video'), isTrue);
    });
    var busy = false;
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        home: const Scaffold(body: Text('Home')),
      ),
    );
    navigator.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => VideoWorkspaceExitGuard(
          files: files,
          operationBusy: () => busy,
          child: const Scaffold(body: Text('Workspace')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    busy = true;
    navigator.currentState!.maybePop();
    await tester.pumpAndSettle();
    expect(find.text('Workspace'), findsOneWidget);
    expect(find.text('Unsaved changes'), findsNothing);
    busy = false;
    navigator.currentState!.maybePop();
    await tester.pumpAndSettle();
    expect(find.text('Workspace'), findsNothing);
    expect(find.text('Home'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await disposeWidgetFixture(
      tester,
      () => Future.wait([files.close(), importer.close()]),
    );
  });

  testWidgets('cancelled save keeps route and document unsaved', (
    tester,
  ) async {
    late VideoWorkspaceImportCubit importer;
    late VideoWorkspaceFiles files;
    final access = FileAccess();
    await tester.runAsync(() async {
      (importer, files, _) = await readyFiles(fileAccess: access);
    });
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        home: const Scaffold(body: Text('Home')),
      ),
    );
    navigator.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => VideoWorkspaceExitGuard(
          files: files,
          child: const Scaffold(body: Text('Workspace')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    navigator.currentState!.maybePop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    // The destination picker cancels: no document write or silent exit.
    access.picker.complete(null);
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pumpAndSettle();
    expect(find.text('Workspace'), findsOneWidget);
    expect(access.file, isNull);
    expect(
      find.text(
        'Video document could not be saved. The previous file is unchanged.',
      ),
      findsNothing,
    );
    expect(files.state.save!.state.error, isNull);
    expect(files.state.save!.hasUnsavedChanges, isTrue);
    await tester.pumpWidget(const SizedBox());
    await disposeWidgetFixture(
      tester,
      () => Future.wait([files.close(), importer.close()]),
    );
  });
  for (final outcome in ['success', 'failure', 'new-edit']) {
    testWidgets(
      'exit after save respects $outcome without losing newer edits',
      (tester) async {
        late VideoWorkspaceImportCubit importer;
        late VideoWorkspaceFiles files;
        final access = FileAccess();
        await tester.runAsync(() async {
          (importer, files, _) = await readyFiles(fileAccess: access);
        });
        final navigator = GlobalKey<NavigatorState>();
        await tester.pumpWidget(
          MaterialApp(
            navigatorKey: navigator,
            home: const Scaffold(body: Text('Home')),
          ),
        );
        navigator.currentState!.push(
          MaterialPageRoute<void>(
            builder: (_) => VideoWorkspaceExitGuard(
              files: files,
              child: const Scaffold(body: Text('Workspace')),
            ),
          ),
        );
        await tester.pumpAndSettle();
        navigator.currentState!.maybePop();
        await tester.pumpAndSettle();
        await tester.tap(find.text('Save'));
        access.picker.complete('/saved.mbsketch-video');
        await tester.pump(const Duration(milliseconds: 20));
        expect(access.started.isCompleted, isTrue);
        {
          if (outcome == 'new-edit') {
            final document = importer.state.workspace!.document;
            document.commit(
              document.state.document.copyWith(title: 'Edited during save'),
            );
          }
          if (outcome == 'failure') {
            access.written.completeError(StateError('External file changed'));
          } else {
            access.written.complete('saved-digest');
          }
        }
        // Session preparation runs in the real async zone; flush callbacks
        // borrowed by its save owner before inspecting navigation.
        await tester.pump();
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pumpAndSettle();
        if (outcome == 'success') {
          expect(find.text('Workspace'), findsNothing);
          expect(find.text('Home'), findsOneWidget);
          expect(files.state.save!.hasUnsavedChanges, isFalse);
        } else {
          expect(find.text('Workspace'), findsOneWidget);
          expect(files.state.save!.hasUnsavedChanges, isTrue);
          expect(
            find.text(
              outcome == 'new-edit' ? 'New edits are still unsaved.' : 'Video document could not be saved. The previous file is unchanged.',
            ),
            findsOneWidget,
          );
        }
        await tester.pumpWidget(const SizedBox());
        await disposeWidgetFixture(
          tester,
          () => Future.wait([files.close(), importer.close()]),
        );
      },
    );
  }
}
