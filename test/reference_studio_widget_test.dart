import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:mbsketch/core/document/domain/project.dart';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:mbsketch/features/reference_studio/domain/sessions/reference_cubit.dart';
import 'package:mbsketch/features/reference_studio/presentation/reference_editor/reference_dialog.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_document.dart';

import 'reference_studio_test.dart' as helpers;
import 'script_studio_test.dart';

// Pixel cropping is covered by native/unit tests; keep widget tests independent
// of the raster thread while testing the actual asynchronous button callback.
class WidgetReferenceCubit extends ReferenceCubit {
  WidgetReferenceCubit({
    required super.projectId,
    required super.repository,
    required super.images,
    required super.planner,
    required super.model,
    super.vectorizer,
  });
  @override
  Future<Uint8List> cropImage(String png, Rect r) async => base64Decode(png);
}

void main() {
  for (final lang in ['en', 'ar']) {
    testWidgets(
      'scene controls restore counts and append a separate board in $lang',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final bytes = (await tester.runAsync(
          () => helpers.png(const Color(0xff222222)),
        ))!;
        final image = base64Encode(bytes);
        final repo = helpers.MemoryReferenceRepository()
          ..doc = ReferenceDocument(
            reference: image,
            requestedSceneCount: 2,
            sceneTransition: 3,
            boards: [
              ReferenceBoard(
                id: 'first',
                title: 'Package',
                prompt: 'Package details',
                image: image,
                approved: true,
              ),
            ],
          );
        final planner = FakeStudioAi();
        final images = helpers.FakeImages(bytes);
        final c = WidgetReferenceCubit(
          projectId: 'p',
          repository: repo,
          images: images,
          planner: planner,
          model: 'test',
        );
        await tester.pumpWidget(
          MaterialApp(
            locale: Locale(lang),
            supportedLocales: const [Locale('en'), Locale('ar')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: ReferenceDialog(cubit: c, canvas: const Size(960, 540)),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('reference-scene-count-2')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('reference-scene-transition-3')),
          findsOneWidget,
        );
        final countControl = find.byKey(
          const ValueKey('reference-scene-count-2'),
        );
        await tester.ensureVisible(countControl);
        await tester.tap(countControl);
        await tester.pumpAndSettle();
        await tester.tap(find.text('3').last);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('reference-scene-count-3')),
          findsOneWidget,
        );
        final add = find.text(lang == 'ar' ? 'إضافة مشهد' : 'Add scene');
        await tester.ensureVisible(add);
        await tester.tap(add);
        await tester.pumpAndSettle();
        final dialog = find.byType(AlertDialog);
        await tester.enterText(
          find.descendant(of: dialog, matching: find.byType(TextField)),
          'Dependency details',
        );
        await tester.tap(
          find.descendant(of: dialog, matching: find.byType(FilledButton)),
        );
        await tester.pumpAndSettle();
        expect(c.state.document.boards, hasLength(2));
        expect(c.state.document.boards.first.image, image);
        expect(c.state.document.boards.first.approved, isTrue);
        expect(c.state.document.boards.last.image, isNull);
        expect(c.state.document.boards.last.prompt, 'Dependency details');
        expect(find.text('2. Dependency details'), findsOneWidget);
        expect(images.calls, 0);
        expect(planner.prompts, isEmpty);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        await c.close();
        await planner.close();
      },
    );

    testWidgets(
      'reference review is usable in $lang and does not replace approved image',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 1000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final data = (await tester.runAsync(
          () => helpers.png(const Color(0xff222222)),
        ))!;
        final image = base64Encode(data);
        final repo = helpers.MemoryReferenceRepository()
          ..doc = ReferenceDocument(
            reference: image,
            boards: [
              ReferenceBoard(
                id: 'board',
                title: 'Board',
                prompt: 'An explanation',
                image: image,
                candidate: image,
                approved: true,
              ),
            ],
          );
        final tracer = helpers.FakeVectorizer();
        final planner = FakeStudioAi(),
            c = WidgetReferenceCubit(
              projectId: 'p',
              repository: repo,
              images: helpers.FakeImages(data),
              planner: planner,
              model: 'test',
              vectorizer: tracer,
            );
        List<Scene>? added;
        await tester.pumpWidget(
          MaterialApp(
            locale: Locale(lang),
            supportedLocales: const [Locale('en'), Locale('ar')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  added = await showDialog<List<Scene>>(
                    context: context,
                    builder: (_) =>
                        ReferenceDialog(cubit: c, canvas: const Size(960, 540)),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        expect(find.byType(Image), findsWidgets);
        expect(c.state.document.boards.single.candidate, isNotNull);
        expect(tester.takeException(), isNull);
        final scriptField = find.byType(TextField).first;
        await tester.enterText(scriptField, 'Unsaved replacement prompt');
        planner.pending = Completer<Map<String, dynamic>>();
        final planning = c.plan('In-flight prompt');
        await tester.pump();
        final clear = find.text(lang == 'ar' ? 'مسح البرمبت' : 'Clear prompt');
        await tester.ensureVisible(clear);
        await tester.tap(clear);
        await tester.pumpAndSettle();
        await planning;
        expect(tester.widget<TextField>(scriptField).controller!.text, isEmpty);
        expect(c.state.busy, false);
        expect(c.state.document.boards.single.image, image);
        expect(c.state.document.reference, image);
        final undo = find.text(lang == 'ar' ? 'تراجع عن المسح' : 'Undo clear');
        await tester.tap(undo);
        await tester.pumpAndSettle();
        expect(
          tester.widget<TextField>(scriptField).controller!.text,
          'Unsaved replacement prompt',
        );
        expect(c.state.document.boards.single.candidate, image);
        expect(tester.takeException(), isNull);
        tracer.fail = true;
        await tester.tap(
          find.text(
            lang == 'ar'
                ? 'تجهيز وإضافة المشاهد المعتمدة'
                : 'Prepare and add approved scenes',
          ),
        );
        await tester.pumpAndSettle();
        expect(added, isNull);
        final feedback = find.byKey(const ValueKey('reference-action-message'));
        expect(feedback, findsOneWidget);
        final feedbackBounds = tester.getRect(feedback);
        expect(feedbackBounds.top, greaterThanOrEqualTo(0));
        expect(feedbackBounds.bottom, lessThan(1000));
        expect(
          find.descendant(of: feedback, matching: find.byType(Text)),
          findsWidgets,
        );
        expect(c.state.document.boards.single.image, image);
        tracer.fail = false;
        await tester.tap(
          find.text(
            lang == 'ar'
                ? 'تجهيز وإضافة المشاهد المعتمدة'
                : 'Prepare and add approved scenes',
          ),
        );
        await tester.pumpAndSettle();
        expect(added, hasLength(1));
        expect(added!.single.graphics, hasLength(2));
        expect(added!.single.graphics.every((g) => g.svg != null), isTrue);
        expect(c.state.document.boards.single.candidate, isNotNull);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        await c.close();
        await planner.close();
      },
    );
  }
}
