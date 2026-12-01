// Original EditorWindow result route with independently reviewed missing-CLI host.
import 'dart:io';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/reference_studio/presentation/reference_editor/reference_dialog.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_scene_repair.dart';
import 'package:mbsketch/features/script_studio/data/codex_executable.dart';

import 'script_discovery_safety_test.dart'
    show MissingExecutablesOnly, isolatedMissingExecutables;
import 'template_addition_workflow_test.dart'
    show installTemplateAudioHost, openTemplateFixture;
import 'library_sidebar_workflow_test.dart' show LibrarySidebarFixture;

class ScriptSupportPaths extends PathProviderPlatform {
  ScriptSupportPaths(this.support, this.previous);
  final String support;
  final PathProviderPlatform previous;
  Completer<String?>? pause;
  Completer<void>? requested;
  @override
  Future<String?> getApplicationSupportPath() {
    final pending = pause;
    if (pending != null) {
      if (!requested!.isCompleted) {
        requested!.complete();
      }
      return pending.future;
    }
    return Future<String?>.value(support);
  }

  @override
  Future<String?> getTemporaryPath() => previous.getTemporaryPath();
}

const validSvg =
    '<svg xmlns="http://www.w3.org/2000/svg" width="40" height="20"><rect width="40" height="20" fill="blue"/></svg>';
Scene addedScene() => Scene(
  id: 'returned',
  sourceJson: {referenceBoardKey: 'board'},
  graphics: [Graphic(id: 'returned-g', svg: validSvg)],
);
Future<void> settleResult(LibrarySidebarFixture f, Future<void> pending) async {
  var complete = false;
  Object? failure;
  StackTrace? stack;
  pending.then<void>(
    (_) {
      complete = true;
    },
    onError: (Object e, StackTrace s) {
      failure = e;
      stack = s;
      complete = true;
    },
  );
  await f.until(() => complete);
  if (failure != null) {
    Error.throwWithStackTrace(failure!, stack!);
  }
  await f.settle();
}

class PendingScript {
  PendingScript(this.future);
  final Future<void> future;
}

Future<PendingScript> openResult(
  LibrarySidebarFixture f,
  MissingExecutablesOnly host,
) async {
  final before = host.requests.length;
  expect(codexExecutableCandidates().toSet(), isolatedMissingExecutables);
  expect(
    await f.tester.runAsync(
      () => findCodexExecutable(codexExecutableCandidates()),
    ),
    isNull,
  );
  expect(host.requests.skip(before).toList(), codexExecutableCandidates());
  final pending = f.window.showScriptStudio() as Future<void>;
  await f.until(() => find.byType(ReferenceDialog).evaluate().isNotEmpty);
  expect(host.requests.length, greaterThanOrEqualTo(before + 12));
  expect(host.requests.every(isolatedMissingExecutables.contains), isTrue);
  return PendingScript(pending);
}

void returnResult(LibrarySidebarFixture f, List<Scene>? result) =>
    Navigator.pop<List<Scene>>(
      f.tester.element(find.byType(ReferenceDialog)),
      result,
    );
void main() {
  late Directory support;
  late PathProviderPlatform previous;
  late ScriptSupportPaths paths;
  setUpAll(() async {
    await LibrarySidebarFixture.fonts();
    await installTemplateAudioHost();
    support = await Directory.systemTemp.createTemp('mbsketch-script-support-');
    previous = PathProviderPlatform.instance;
    paths = ScriptSupportPaths(support.path, previous);
    PathProviderPlatform.instance = paths;
    addTearDown(() async {
      PathProviderPlatform.instance = previous;
      await support.delete(recursive: true);
    });
  });
  for (final outcome in ['cancel', 'empty', 'append']) {
    testWidgets('actual script result $outcome preserves history policy', (
      tester,
    ) async {
      final host = MissingExecutablesOnly();
      await IOOverrides.runWithIOOverrides(() async {
        final f = await openTemplateFixture(tester);
        final editor = f.window.editor;
        editor.load(
          DoodleProject(
            id: 'qa',
            scenes: [Scene(id: 'base')],
          ),
        );
        await f.settle();
        final original = editor.state.project;
        final pending = (await openResult(f, host)).future;
        returnResult(
          f,
          outcome == 'cancel'
              ? null
              : outcome == 'empty'
              ? <Scene>[]
              : [addedScene()],
        );
        await settleResult(f, pending);
        if (outcome == 'append') {
          expect(editor.state.project.scenes.map((Scene s) => s.id), [
            'base',
            'returned',
          ]);
          expect(editor.state.sceneIndex, 1);
          final applied = editor.state.project;
          editor.undo();
          expect(editor.state.project.toJson(), original.toJson());
          editor.redo();
          expect(editor.state.project.toJson(), applied.toJson());
        } else {
          expect(identical(editor.state.project, original), isTrue);
          expect(editor.canUndo, isFalse);
        }
      }, host);
    });
  }
  for (final change in ['different', 'return', 'same-id']) {
    testWidgets('actual script result current project $change', (tester) async {
      final host = MissingExecutablesOnly();
      await IOOverrides.runWithIOOverrides(() async {
        final f = await openTemplateFixture(tester);
        final editor = f.window.editor;
        editor.load(
          DoodleProject(
            id: 'qa',
            scenes: [Scene(id: 'base')],
          ),
        );
        await f.settle();
        final original = editor.state.project;
        final pending = (await openResult(f, host)).future;
        editor.load(
          DoodleProject(
            id: change == 'same-id' ? 'qa' : 'other',
            title: 'latest',
            scenes: [Scene(id: 'current')],
          ),
        );
        if (change == 'return') {
          editor.load(original.copyWith(title: 'latest'));
        }
        final current = editor.state.project;
        returnResult(f, [addedScene()]);
        await settleResult(f, pending);
        if (change == 'different') {
          expect(identical(editor.state.project, current), isTrue);
          expect(editor.canUndo, isFalse);
        } else {
          expect(editor.state.project.title, 'latest');
          expect(
            editor.state.project.scenes.first.id,
            change == 'return' ? 'base' : 'current',
          );
          expect(editor.state.project.scenes.last.id, 'returned');
          expect(editor.state.sceneIndex, 1);
        }
      }, host);
    });
  }
  testWidgets(
    'actual script duplicate board leaves project and history unchanged',
    (tester) async {
      final host = MissingExecutablesOnly();
      await IOOverrides.runWithIOOverrides(() async {
        final f = await openTemplateFixture(tester);
        final editor = f.window.editor;
        editor.load(DoodleProject(id: 'qa', scenes: [addedScene()]));
        await f.settle();
        final original = editor.state.project;
        final pending = (await openResult(f, host)).future;
        returnResult(f, [addedScene().copyWith(id: 'revision')]);
        await settleResult(f, pending);
        expect(identical(editor.state.project, original), isTrue);
        expect(editor.canUndo, isFalse);
      }, host);
    },
  );
  testWidgets('actual script result retains unrelated current edits', (
    tester,
  ) async {
    final host = MissingExecutablesOnly();
    await IOOverrides.runWithIOOverrides(() async {
      final f = await openTemplateFixture(tester);
      final editor = f.window.editor;
      editor.load(
        DoodleProject(
          id: 'qa',
          scenes: [Scene(id: 'base')],
        ),
      );
      await f.settle();
      final pending = (await openResult(f, host)).future;
      editor.change(
        editor.state.project.copyWith(title: 'changed while pending'),
      );
      returnResult(f, [addedScene()]);
      await settleResult(f, pending);
      expect(editor.state.project.title, 'changed while pending');
      expect(editor.state.project.scenes.last.id, 'returned');
    }, host);
  });
  testWidgets(
    'actual script explicit repair preserves manual scene and layer properties',
    (tester) async {
      final host = MissingExecutablesOnly();
      await IOOverrides.runWithIOOverrides(() async {
        final f = await openTemplateFixture(tester);
        final editor = f.window.editor;
        final originalGraphic = Graphic(
          id: 'ref',
          svg: validSvg,
          x: 17,
          y: 29,
          width: 80,
          height: 40,
          rotation: .3,
          delay: 2,
          duration: 3,
          sourceJson: {
            'FlutterReferenceSource': {'png': 'old'},
          },
        );
        final manual = Graphic(id: 'manual', svg: validSvg, x: 5);
        editor.load(
          DoodleProject(
            id: 'qa',
            scenes: [
              Scene(
                id: 'kept',
                holdDuration: 7,
                transitionOverride: 3,
                graphics: [originalGraphic, manual],
              ),
            ],
          ),
        );
        await f.settle();
        final original = editor.state.project;
        final pending = (await openResult(f, host)).future;
        final newSvg = validSvg.replaceAll('blue', 'red');
        returnResult(f, [
          Scene(
            id: 'repair',
            sourceJson: {referenceRepairKey: true},
            graphics: [
              Graphic(
                id: 'ref',
                svg: newSvg,
                sourceJson: {
                  'FlutterReferenceSource': {'png': 'new'},
                },
              ),
            ],
          ),
        ]);
        await settleResult(f, pending);
        final scene = editor.state.scene;
        expect(scene.id, 'kept');
        expect(scene.holdDuration, 7);
        expect(scene.transitionOverride, 3);
        expect(scene.graphics[1].toJson(), manual.toJson());
        final graphic = scene.graphics.first;
        expect(graphic.svg, newSvg);
        expect(graphic.id, 'ref');
        expect(graphic.x, 17);
        expect(graphic.y, 29);
        expect(graphic.width, 80);
        expect(graphic.height, 40);
        expect(graphic.rotation, .3);
        expect(graphic.delay, 2);
        expect(graphic.duration, 3);
        expect(editor.state.sceneIndex, 0);
        editor.undo();
        expect(editor.state.project.toJson(), original.toJson());
      }, host);
    },
  );

  testWidgets('actual script factory await ignores result after editor close', (
    tester,
  ) async {
    final host = MissingExecutablesOnly();
    await IOOverrides.runWithIOOverrides(() async {
      final f = await openTemplateFixture(tester);
      final editor = f.window.editor;
      editor.load(
        DoodleProject(
          id: 'qa',
          scenes: [Scene(id: 'base')],
        ),
      );
      await f.settle();
      final original = editor.state.project;
      expect(
        await tester.runAsync(
          () => findCodexExecutable(codexExecutableCandidates()),
        ),
        isNull,
      );
      expect(host.requests, codexExecutableCandidates());
      paths.pause = Completer<String?>();
      paths.requested = Completer<void>();
      addTearDown(() {
        if (!paths.pause!.isCompleted) {
          paths.pause!.complete(support.path);
        }
        paths.pause = null;
        paths.requested = null;
      });
      var completed = false;
      Object? failure;
      final pending = f.window.showScriptStudio() as Future<void>;
      pending.then<void>(
        (_) {
          completed = true;
        },
        onError: (Object e, StackTrace s) {
          failure = e;
          completed = true;
        },
      );
      await f.until(() => paths.requested!.isCompleted);
      expect(find.byType(ReferenceDialog), findsNothing);
      await tester.pumpWidget(const SizedBox());
      expect(editor.isClosed, isTrue);
      paths.pause!.complete(support.path);
      await f.until(() => completed);
      expect(failure, isNull);
      expect(identical(editor.state.project, original), isTrue);
      expect(find.byType(ReferenceDialog), findsNothing);
      expect(
        host.requests,
        codexExecutableCandidates(),
        reason: 'Factory mounted guard closes before connecting AI',
      );
    }, host);
  });
}
