import 'support/arb_catalog.dart';

// Characterizes the original real EditorWindow image-settings consumer.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/document/domain/raster_artwork.dart';
import 'package:mbsketch/features/image_elements/presentation/image_editor/image_element_dialog.dart';
import 'package:mbsketch/features/design_system/presentation/fields/numeric_field.dart';

import 'selected_geometry_workflow_test.dart' show SelectedGeometryFixture;

class ImageSettingsFixture {
  ImageSettingsFixture(this.base);
  final SelectedGeometryFixture base;
  dynamic get window => base.window;
  dynamic get editor => base.editor;
  WidgetTester get tester => base.tester;
  Graphic get image => base.value();
  String tr(String key) => expectedUiText(window.context as BuildContext, key);
  Finder get dialog => find.byType(ImageElementDialog);
  Finder get button => find.descendant(
    of: find.byKey(const ValueKey('layer-inspector-selected')),
    matching: find.widgetWithText(OutlinedButton, tr('Image settings')),
  );
  Finder field(String label) => find.descendant(
    of: find.descendant(
      of: dialog,
      matching: find.byWidgetPredicate(
        (w) => w is NumericField && w.label == label,
      ),
    ),
    matching: find.byType(TextField),
  );
  Future<void> number(String label, String value) async {
    await tester.ensureVisible(field(label));
    await tester.enterText(field(label), value);
    await base.settle();
  }

  Future<void> openFromButton() async {
    await tester.ensureVisible(button);
    await base.base.tap(button);
    await base.base.until(() => dialog.evaluate().isNotEmpty);
    await base.settle();
  }

  Future<void> apply() async {
    await base.base.tap(
      find.descendant(
        of: dialog,
        matching: find.widgetWithText(FilledButton, tr('Apply')),
      ),
    );
    await base.base.until(
      () => dialog.evaluate().isEmpty && !base.editor.state.busy,
    );
    await base.settle();
  }

  Future<void> cancel() async {
    await base.base.tap(
      find.descendant(
        of: dialog,
        matching: find.widgetWithText(TextButton, tr('Cancel')),
      ),
    );
    await base.base.until(() => dialog.evaluate().isEmpty);
  }

  static Future<ImageSettingsFixture> open(
    WidgetTester tester, {
    String locale = 'en',
    bool locked = false,
  }) async => ImageSettingsFixture(
    await SelectedGeometryFixture.open(
      tester,
      locale: locale,
      kind: 'raster',
      locked: locked,
    ),
  );
}

void main() {
  setUpAll(SelectedGeometryFixture.fonts);
  for (final locale in ['en', 'ar']) {
    testWidgets(
      'actual image settings crop timing Apply and UndoRedo $locale',
      (tester) async {
        final f = await ImageSettingsFixture.open(tester, locale: locale);
        final before = f.editor.state.project;
        final original = f.image;
        await f.openFromButton();
        await f.number('Crop width (%)', '50');
        await f.number('Delay (s)', '2');
        await f.number('Duration (s)', '3');
        await f.apply();
        expect(f.image.width, 120);
        expect(f.image.height, 120);
        expect(f.image.delay, 2);
        expect(f.image.duration, 3);
        expect(f.image.id, original.id);
        expect(rasterCrop(rasterArtwork(f.image)!).width, .5);
        expect(
          rasterArtwork(f.image)!['bytes'],
          rasterArtwork(original)!['bytes'],
        );
        expect(f.editor.state.selection, contains(original.id));
        final applied = f.editor.state.project;
        f.editor.undo();
        expect(f.editor.state.project, same(before));
        expect(f.editor.canUndo, isFalse);
        f.editor.redo();
        expect(f.editor.state.project, same(applied));
      },
    );
    testWidgets('actual image settings Cancel discards draft $locale', (
      tester,
    ) async {
      final f = await ImageSettingsFixture.open(tester, locale: locale);
      final before = f.editor.state.project;
      await f.openFromButton();
      await f.number('Crop width (%)', '50');
      await f.number('Delay (s)', '2');
      await f.cancel();
      expect(f.editor.state.project, same(before));
      expect(f.editor.canUndo, isFalse);
    });
  }
  testWidgets('locked image has disabled actual settings consumer', (
    tester,
  ) async {
    final f = await ImageSettingsFixture.open(tester, locked: true);
    expect(tester.widget<OutlinedButton>(f.button).onPressed, isNull);
    expect(f.dialog, findsNothing);
  });
  testWidgets(
    'same element change is replaced by original completed draft policy',
    (tester) async {
      final f = await ImageSettingsFixture.open(tester);
      final original = f.image;
      await f.openFromButton();
      f.editor.updateGraphic(original.copyWith(name: 'newer', x: 999));
      await f.base.settle();
      await f.number('Delay (s)', '2');
      await f.apply();
      expect(f.image.name, original.name);
      expect(f.image.x, original.x);
      expect(f.image.delay, 2);
    },
  );
  testWidgets('unrelated edit survives image completion', (tester) async {
    final f = await ImageSettingsFixture.open(tester);
    await f.openFromButton();
    final other = f.base.value('unrelated').copyWith(x: 999);
    f.editor.updateGraphic(other);
    await f.base.settle();
    await f.number('Delay (s)', '2');
    await f.apply();
    expect(f.base.value('unrelated'), same(other));
    expect(f.image.delay, 2);
  });
  testWidgets('deleted image is not readded after Apply', (tester) async {
    final f = await ImageSettingsFixture.open(tester);
    await f.openFromButton();
    f.editor.deleteSelection();
    await f.base.settle();
    final afterDelete = f.editor.state.project;
    await f.number('Delay (s)', '2');
    await f.apply();
    expect(f.editor.state.project, same(afterDelete));
    expect(
      f.editor.state.scene.graphics.any((Graphic g) => g.id == 'selected'),
      isFalse,
    );
  });
  testWidgets('delete and recreate same ID qualifies under current policy', (
    tester,
  ) async {
    final f = await ImageSettingsFixture.open(tester);
    final original = f.image;
    await f.openFromButton();
    f.editor.deleteSelection();
    f.editor.add(original.copyWith(name: 'replacement', x: 999));
    await f.base.settle();
    await f.number('Delay (s)', '2');
    await f.apply();
    expect(f.image.name, original.name);
    expect(f.image.x, original.x);
    expect(f.image.delay, 2);
  });
  for (final change in ['project', 'scene', 'return', 'same-id-reload']) {
    testWidgets('image result current ID-only context policy $change', (
      tester,
    ) async {
      final f = await ImageSettingsFixture.open(tester);
      final originalProject = f.editor.state.project;
      await f.openFromButton();
      if (change == 'scene') {
        f.editor.load(
          originalProject.copyWith(
            scenes: <Scene>[
              ...originalProject.scenes,
              Scene(id: 'different'),
            ],
          ),
        );
        f.editor.selectScene(1);
      } else if (change == 'same-id-reload') {
        f.editor.load(originalProject.copyWith(title: 'reloaded'));
      } else {
        f.editor.load(
          DoodleProject(
            id: 'different',
            scenes: [Scene(id: 'different')],
          ),
        );
        if (change == 'return') f.editor.load(originalProject);
      }
      await f.base.settle();
      final beforeApply = f.editor.state.project;
      await f.number('Delay (s)', '2');
      await f.apply();
      if (change == 'project' || change == 'scene') {
        expect(f.editor.state.project, same(beforeApply));
      } else {
        expect(f.image.delay, 2);
        expect(f.editor.state.project.id, originalProject.id);
        if (change == 'same-id-reload') {
          expect(f.editor.state.project.title, 'reloaded');
        }
      }
    });
  }
}
