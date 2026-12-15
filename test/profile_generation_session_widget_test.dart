import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/reference_studio/domain/sessions/reference_cubit.dart';
import 'package:mbsketch/features/reference_studio/presentation/reference_editor/reference_dialog.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_document.dart';
import 'package:mbsketch/core/generation/contracts/codex_failure.dart';

import 'design_profile_ai_test.dart' show ProfileImages;
import 'design_profiles_test.dart' show profile;
import 'profile_generation_session_test.dart'
    show MemoryGenerationSessions, FailingReviewer;
import 'profile_visual_review_fixture.dart';
import 'reference_studio_test.dart' show MemoryReferenceRepository, png;

void main() {
  for (final locale in ['en', 'ar']) {
    testWidgets(
      'saved generation resumes from the localized narrow dialog in $locale',
      (tester) async {
        tester.view.physicalSize = const Size(640, 500);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final bytes = (await tester.runAsync(
          () => png(const Color(0xff375b93)),
        ))!;
        final selected = profile();
        final drafts = MemoryReferenceRepository()
          ..doc = ReferenceDocument(
            reference: base64Encode(bytes),
            profile: selected,
            boards: [
              ReferenceBoard(
                id: 'board',
                title: 'Without Pub?',
                prompt: 'Detailed capabilities',
                profile: selected,
                image: base64Encode(bytes),
                approved: true,
              ),
            ],
          );
        final sessions = MemoryGenerationSessions();
        final ai = FailingReviewer()
          ..error = const CodexFailure('limitReached');
        final images = ProfileImages(bytes);
        ReferenceCubit create() => ReferenceCubit(
          projectId: 'qa',
          repository: drafts,
          images: images,
          planner: ai,
          model: 'test',
          ownsImages: false,
          generationSessions: sessions,
        );
        var cubit = create();
        await tester.runAsync(() async {
          await cubit.load();
          await cubit.generate('board', 'Keep user wording');
          await cubit.close();
        });
        cubit = create();
        ai.error = null;
        ai.reviews.add(passingProfileReview(selected.references.length));
        await tester.pumpWidget(
          MaterialApp(
            locale: Locale(locale),
            supportedLocales: const [Locale('en'), Locale('ar')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            theme: ThemeData(
              brightness: locale == 'ar' ? Brightness.dark : Brightness.light,
            ),
            home: ReferenceDialog(cubit: cubit, canvas: const Size(960, 540)),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.text(
            locale == 'ar' ? 'جلسة توليد محفوظة' : 'Saved generation session',
          ),
          findsOneWidget,
        );
        expect(find.textContaining('limitReached'), findsWidgets);
        final resume = find.text(
          locale == 'ar'
              ? 'استكمال التوليد المحفوظ'
              : 'Resume saved generation',
        );
        await tester.ensureVisible(resume);
        await tester.tap(resume);
        await tester.runAsync(() async {
          while (cubit.state.busy) {
            await Future<void>.delayed(Duration.zero);
          }
        });
        await tester.pumpAndSettle();
        expect(images.calls, 1);
        expect(cubit.state.document.boards.single.candidate, isNotNull);
        expect(cubit.state.document.boards.single.image, base64Encode(bytes));
        expect(cubit.state.message, isEmpty);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        await cubit.close();
        await ai.close();
        await images.close();
      },
    );
  }
}
