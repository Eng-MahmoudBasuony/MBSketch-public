import 'support/async_test_driver.dart';

// Existing public dialog/store seam complements
// the real EditorWindow consumer baseline without a production hook.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/image_elements/presentation/image_editor/image_element_dialog.dart';
import 'package:mbsketch/features/design_system/presentation/fields/numeric_field.dart';

import 'selected_geometry_workflow_test.dart' show SelectedGeometryFixture;

class PreparedImageStore extends ArtworkStore {
  final started = Completer<Graphic>();
  final release = Completer<void>();
  bool fail = false;
  @override
  Future<Artwork> load(Graphic g) async {
    final art = await super.load(g);
    if (g.delay == 2) {
      if (!started.isCompleted) started.complete(g);
      await release.future;
      if (fail) throw StateError('QA preparation failed');
    }
    return art;
  }
}

void registerStoreCleanup(WidgetTester tester, PreparedImageStore store) {
  addTearDown(() async {
    if (!store.release.isCompleted) store.release.complete();
    await (() async {
      await tester.pumpWidget(const SizedBox());
      for (var i = 0; i < 20; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester
            .pump(const Duration(milliseconds: 40))
            .timeout(const Duration(seconds: 3));
      }
      await pumpPendingOperation(tester, store.dispose(), maxFrames: 300);
    })();
  });
}

Future<void> boundedUntil(WidgetTester tester, bool Function() done) async =>
    (() async {
      for (var i = 0; i < 300 && !done(); i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester
            .pump(const Duration(milliseconds: 40))
            .timeout(const Duration(seconds: 3));
      }
      expect(done(), isTrue, reason: 'Image preparation boundary timeout');
    })();
Future<void> installImageDialog(
  WidgetTester tester,
  PreparedImageStore store,
  ValueChanged<Graphic?> complete,
) async {
  await tester.pumpWidget(
    MaterialApp(
      supportedLocales: const [Locale('en'), Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () async {
              complete(
                await showDialog<Graphic>(
                  context: context,
                  builder: (_) => ImageElementDialog(
                    graphic: SelectedGeometryFixture.graphic('raster'),
                    artworks: store,
                  ),
                ),
              );
            },
            child: const Text('Open image'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open image'));
  await boundedUntil(
    tester,
    () =>
        find.byKey(const ValueKey('image-crop-preview')).evaluate().isNotEmpty,
  );
}

Future<void> applyDelayedImage(WidgetTester tester) async {
  final field = find.descendant(
    of: find.byWidgetPredicate(
      (w) => w is NumericField && w.label == 'Delay (s)',
    ),
    matching: find.byType(TextField),
  );
  await tester.ensureVisible(field);
  await tester.enterText(field, '2');
  await tester.pump();
  await tester.tap(find.widgetWithText(FilledButton, 'Apply'));
}

void main() {
  setUpAll(SelectedGeometryFixture.fonts);
  testWidgets(
    'real Apply awaits artwork and keeps controls disabled before result',
    (tester) async {
      final store = PreparedImageStore();
      Graphic? result;
      var completed = false;
      registerStoreCleanup(tester, store);
      await installImageDialog(tester, store, (g) {
        result = g;
        completed = true;
      });
      await applyDelayedImage(tester);
      await boundedUntil(tester, () => store.started.isCompleted);
      // The completed decode gate may precede the setState rebuild frame.
      await tester.pump();
      expect(completed, isFalse);
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Apply'))
            .onPressed,
        isNull,
      );
      expect(
        tester
            .widget<TextButton>(find.widgetWithText(TextButton, 'Cancel'))
            .onPressed,
        isNull,
      );
      store.release.complete();
      await boundedUntil(tester, () => completed);
      expect(result!.width, 120);
      expect(result!.height, 60);
      expect(result!.delay, 2);
      expect(result!.id, 'selected');
    },
  );
  testWidgets(
    'failed real preparation keeps draft and existing message then retries',
    (tester) async {
      final store = PreparedImageStore()..fail = true;
      Graphic? result;
      var completed = false;
      registerStoreCleanup(tester, store);
      await installImageDialog(tester, store, (g) {
        result = g;
        completed = true;
      });
      await applyDelayedImage(tester);
      await boundedUntil(tester, () => store.started.isCompleted);
      store.release.complete();
      await boundedUntil(
        tester,
        () => find.text('Could not apply image settings').evaluate().isNotEmpty,
      );
      expect(completed, isFalse);
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Apply'))
            .onPressed,
        isNotNull,
      );
      store.fail = false;
      await tester.tap(find.widgetWithText(FilledButton, 'Apply'));
      await boundedUntil(tester, () => completed);
      expect(result!.delay, 2);
      expect(result!.height, 60);
    },
  );
  testWidgets(
    'barrier dismiss during real preparation cannot pop later dialog',
    (tester) async {
      final store = PreparedImageStore();
      var completed = false;
      Graphic? result;
      registerStoreCleanup(tester, store);
      await installImageDialog(tester, store, (g) {
        completed = true;
        result = g;
      });
      await applyDelayedImage(tester);
      await boundedUntil(tester, () => store.started.isCompleted);
      await tester.runAsync(() => tester.tapAt(const Offset(2, 2)));
      await boundedUntil(tester, () => completed);
      await boundedUntil(
        tester,
        () => find.byType(ImageElementDialog).evaluate().isEmpty,
      );
      expect(result, isNull);
      await tester.tap(find.text('Open image'));
      await boundedUntil(
        tester,
        () => find.byType(ImageElementDialog).evaluate().isNotEmpty,
      );
      store.release.complete();
      await (() async {
        for (var i = 0; i < 20; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)),
          );
          await tester.pump();
        }
      })();
      expect(find.byType(ImageElementDialog), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
