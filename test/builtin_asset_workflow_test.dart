import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/library/presentation/library_manager/widgets/library_catalog_grid.dart';

import 'library_sidebar_workflow_test.dart' show LibrarySidebarFixture;
import 'template_addition_workflow_test.dart' show TemplateAssets;

Future<(LibrarySidebarFixture, TemplateAssets, Future<void>?)> heldAsset(
  WidgetTester tester, {
  String locale = 'en',
  bool captureOperation = false,
}) async {
  final f = await LibrarySidebarFixture.open(tester, locale: locale);
  await f.query(locale == 'ar' ? 'مستطيل' : 'rectangle');
  final List<Map<String, dynamic>> catalog =
      (f.window.catalog as List<Map<String, dynamic>>);
  final item = catalog.singleWhere((v) => v['name'] == 'Rectangle');
  final gate = TemplateAssets(item['asset'] as String);
  addTearDown(() {
    if (!gate.release.isCompleted) gate.release.complete();
  });
  gate.install();
  Future<void>? pending;
  if (captureOperation) {
    await tester.runAsync(() async {
      // Existing real view intent: unlike InkWell's void callback this exposes
      // the guarded completion for an exact close-lifecycle oracle.
      pending = tester
          .widget<LibraryCatalogGrid>(find.byType(LibraryCatalogGrid))
          .onAddBuiltIn(item);
    });
  } else {
    await f.tap(f.card(locale == 'ar' ? 'مستطيل' : 'Rectangle'));
  }
  await f.until(() => gate.requested.isCompleted);
  return (f, gate, pending);
}

void main() {
  setUpAll(LibrarySidebarFixture.fonts);
  for (final locale in ['en', 'ar']) {
    testWidgets('actual builtin asset waits, adds one history step $locale', (
      tester,
    ) async {
      final (f, gate, _) = await heldAsset(tester, locale: locale);
      final original = f.editor.state.project;
      expect(f.editor.state.busy, isFalse);
      gate.release.complete();
      await f.until(() => !identical(f.editor.state.project, original));
      final changed = f.editor.state.project;
      final graphic = f.editor.state.scene.graphics.last;
      expect(graphic.name, 'Rectangle');
      expect(graphic.svg, contains('<svg'));
      expect(
        original.scenes.first.graphics.any((g) => g.id == graphic.id),
        isFalse,
      );
      expect(f.editor.state.selection, {graphic.id});
      f.editor.undo();
      expect(f.editor.state.project, same(original));
      f.editor.redo();
      expect(f.editor.state.project, same(changed));
      expect(tester.takeException(), isNull);
    });
  }

  for (final mode in ['project', 'scene', 'leave-return', 'same-id-reload']) {
    testWidgets('builtin pending load uses current context $mode', (
      tester,
    ) async {
      final (f, gate, _) = await heldAsset(tester);
      final original = f.editor.state.project;
      final second = DoodleProject(
        id: 'builtin-other-project',
        title: 'Builtin other project',
        settings: original.settings,
        scenes: [Scene(id: 'builtin-other-scene')],
      );
      switch (mode) {
        case 'project':
          f.editor.load(second);
        case 'scene':
          f.editor.addScene();
        case 'leave-return':
          f.editor.load(second);
          f.editor.load(original);
        case 'same-id-reload':
          f.editor.load(original.copyWith(title: 'Reloaded current project'));
      }
      // Existing Cubit seam while the async asset is pending; not a claim that
      // a native chooser/modal is involved in this tile operation.
      final target = f.editor.state.project;
      final targetScene = f.editor.state.scene;
      gate.release.complete();
      await f.until(
        () =>
            f.editor.state.scene.graphics.length ==
            targetScene.graphics.length + 1,
      );
      expect(f.editor.state.project.id, target.id);
      expect(f.editor.state.scene.id, targetScene.id);
      expect(f.editor.state.scene.graphics.last.name, 'Rectangle');
      f.editor.undo();
      expect(f.editor.state.project, same(target));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('builtin tile load failure leaves project, valid retry works', (
    tester,
  ) async {
    final (f, gate, _) = await heldAsset(tester);
    final original = f.editor.state.project;
    gate.fail = true;
    gate.release.complete();
    await f.until(
      () => find.textContaining('Unable to load asset').evaluate().isNotEmpty,
    );
    expect(f.editor.state.project, same(original));
    rootBundle.clear();
    gate.fail = false;
    await f.tap(f.card('Rectangle'));
    await f.until(() => !identical(f.editor.state.project, original));
    expect(f.editor.state.scene.graphics.last.name, 'Rectangle');
    expect(tester.takeException(), isNull);
  });

  testWidgets('builtin pending load does not recreate closed editor', (
    tester,
  ) async {
    final (f, gate, pending) = await heldAsset(tester, captureOperation: true);
    final original = f.editor.state.project;
    await tester.pumpWidget(const SizedBox());
    expect(f.window.mounted, isFalse);
    expect(f.editor.isClosed, isTrue);
    await tester.runAsync(() async {
      gate.release.complete();
      await pending!.timeout(const Duration(seconds: 3));
    });
    expect(f.editor.state.project, same(original));
    expect(find.textContaining('Unable to load asset'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
