import 'dart:convert';
import 'dart:typed_data';

import 'package:mbsketch/features/reference_studio/domain/reference_document.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/reference_studio/domain/sessions/reference_cubit.dart';
import 'package:mbsketch/features/reference_studio/presentation/reference_editor/reference_dialog.dart';

import 'reference_studio_test.dart' as helpers;
import 'script_studio_test.dart';

class ModelImages extends helpers.FakeImages {
  ModelImages(super.output);
  String? lastModel;
  @override
  Future<List<Map<String, dynamic>>> regions({
    required String model,
    required Uint8List image,
  }) {
    lastModel = model;
    return super.regions(model: model, image: image);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'reference requests use model changes made through the secondary studio',
    () async {
      final bytes = await helpers.png(const Color(0xff123456));
      final image = base64Encode(bytes);
      final images = ModelImages(bytes);
      var selected = 'initial-model';
      final repository = helpers.MemoryReferenceRepository()
        ..doc = ReferenceDocument(
          reference: image,
          boards: [
            ReferenceBoard(
              id: 'board',
              title: 'Board',
              prompt: '',
              image: image,
              approved: true,
            ),
          ],
        );
      final cubit = ReferenceCubit(
        projectId: 'model',
        repository: repository,
        images: images,
        planner: FakeStudioAi(),
        model: 'initial-model',
        modelProvider: () => selected,
      );
      addTearDown(cubit.close);
      await cubit.load();
      selected = 'changed-model';
      await cubit.suggestRegions('board');
      expect(images.lastModel, 'changed-model');
      expect(cubit.state.document.boards.single.image, image);
      expect(cubit.state.document.boards.single.parts, hasLength(2));
    },
  );
  for (final language in ['en', 'ar']) {
    testWidgets(
      'optional script entry preserves reference draft on return and forwards results in $language',
      (tester) async {
        final bytes = (await tester.runAsync(
          () => helpers.png(const Color(0xff123456)),
        ))!;
        final cubit = ReferenceCubit(
          projectId: 'navigation',
          repository: helpers.MemoryReferenceRepository(),
          images: helpers.FakeImages(bytes),
          planner: FakeStudioAi(),
          model: 'test-model',
        );
        addTearDown(cubit.close);
        var opens = 0;
        List<Scene>? returned;
        final scene = Scene(name: 'Script result');
        await tester.pumpWidget(
          MaterialApp(
            locale: Locale(language),
            supportedLocales: const [Locale('en'), Locale('ar')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  returned = await showDialog<List<Scene>>(
                    context: context,
                    builder: (_) => ReferenceDialog(
                      cubit: cubit,
                      canvas: const Size(960, 540),
                      onOpenScriptStudio: () async {
                        opens++;
                        return opens == 1 ? null : [scene];
                      },
                    ),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        final original = cubit.state.document;
        final link = find.text(
          language == 'ar' ? 'استوديو الاسكريبت' : 'Script studio',
        );
        expect(link, findsOneWidget);
        await tester.tap(link);
        await tester.pumpAndSettle();
        expect(returned, isNull);
        expect(cubit.state.document, same(original));
        expect(find.byType(ReferenceDialog), findsOneWidget);
        await tester.tap(link);
        await tester.pumpAndSettle();
        expect(returned, [scene]);
        expect(find.byType(ReferenceDialog), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
