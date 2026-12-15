import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/reference_studio/domain/sessions/reference_cubit.dart';
import 'package:mbsketch/features/reference_studio/presentation/reference_editor/reference_dialog.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_document.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_scene_repair.dart';

import 'reference_studio_test.dart' as helpers;
import 'script_studio_test.dart';

void main() {
  for (final lang in ['en', 'ar']) {
    testWidgets('explicit reference repair returns update intent in $lang', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 1000);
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
          boards: [
            ReferenceBoard(
              id: 'b',
              title: 'Board',
              prompt: '',
              approved: true,
              image: image,
            ),
          ],
        );
      final c = ReferenceCubit(
        projectId: 'p',
        repository: repo,
        images: helpers.FakeImages(bytes),
        planner: FakeStudioAi(),
        model: 'test',
        vectorizer: helpers.FakeVectorizer(),
      );
      addTearDown(c.close);
      List<Scene>? result;
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(lang),
          supportedLocales: const [Locale('en'), Locale('ar')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await showDialog<List<Scene>>(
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
      await tester.tap(
        find.text(lang == 'ar' ? 'تعديلات متقدمة' : 'Advanced adjustments'),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.text(
          lang == 'ar'
              ? 'إصلاح الرسومات المعتمدة وتحديثها'
              : 'Repair and update approved artwork',
        ),
      );
      await tester.pumpAndSettle();
      expect(result, hasLength(1));
      expect(result!.single.sourceJson[referenceRepairKey], true);
      expect(result!.single.graphics.single.svg, isNotNull);
      expect(c.state.document.boards.single.image, image);
      expect(tester.takeException(), isNull);
    });
  }
}
