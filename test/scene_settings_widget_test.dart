import 'support/arb_catalog.dart';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/scene_settings/presentation/scene_settings/scene_settings_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';

import 'camera_audio_settings_workflow_test.dart'
    show SettingsApplicationFixture;
import 'library_sidebar_workflow_test.dart' show LibrarySidebarFixture;
import 'support/async_test_driver.dart';

void main() {
  setUpAll(LibrarySidebarFixture.fonts);
  for (final locale in ['en', 'ar']) {
    testWidgets(
      'scene dialog rejects a template-selected scene change $locale',
      (tester) async {
        final f = await SettingsApplicationFixture.create(
          tester,
          locale: locale,
        );
        final Future<void> dialog = f.window.sceneSettings();
        await f.open();
        await tester.enterText(
          find
              .descendant(of: f.dialog, matching: find.byType(TextFormField))
              .first,
          'Local old scene',
        );
        f.editor.addScene(template: Scene(name: 'New template scene'));
        await f.base.settle();
        final current = f.editor.state.project;
        await f.action('Apply');
        expect(
          find.text(
            expectedUiText(
              f.window.context as BuildContext,
              sceneSettingsConflict,
            ),
          ),
          findsOneWidget,
        );
        expect(f.editor.state.project, same(current));
        expect(f.editor.state.scene.name, 'New template scene');
        await f.action('Cancel');
        await pumpPendingOperation(tester, dialog);
        expect(f.editor.state.project, same(current));
        expect(tester.takeException(), isNull);
      },
    );
  }
}
