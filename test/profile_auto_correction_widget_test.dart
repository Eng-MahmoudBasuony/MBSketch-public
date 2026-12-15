import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/reference_studio/domain/sessions/reference_cubit.dart';
import 'package:mbsketch/features/reference_studio/presentation/reference_editor/reference_dialog.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_document.dart';

import 'design_profile_ai_test.dart' show ProfileImages;
import 'design_profiles_test.dart' show profile;
import 'profile_visual_fidelity_test.dart' show Reviewer, rejected, repairPlan;
import 'reference_studio_test.dart' show png, MemoryReferenceRepository;

void main() {
  for (final locale in ['en', 'ar']) {
    testWidgets(
      'automatic repair progress and stop preserve artwork in $locale',
      (tester) async {
        tester.view.physicalSize = const Size(1100, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final bytes = (await tester.runAsync(
          () => png(const Color(0xff375b93)),
        ))!;
        final selected = profile();
        final repository = MemoryReferenceRepository()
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
        final reviewer = Reviewer()
          ..reviews.addAll([
            rejected(selected.references.length),
            rejected(selected.references.length),
            rejected(selected.references.length),
          ])
          ..pendingAtCall = 4
          ..reviewPending = Completer<Map<String, dynamic>>();
        final images = ProfileImages(bytes);
        final cubit = ReferenceCubit(
          projectId: 'qa',
          repository: repository,
          images: images,
          planner: reviewer,
          model: 'test',
          ownsImages: false,
        );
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
        final before = cubit.state.document.encode();
        late Future<void> work;
        await tester.runAsync(() async {
          work = cubit.generate('board', '');
          while (reviewer.contexts.length < 4) {
            await Future<void>.delayed(Duration.zero);
          }
        });
        await tester.pump();
        expect(
          find.text(
            locale == 'ar'
                ? 'جارٍ إعادة تخطيط الرسم تلقائيًا لمعالجة الاختلافات البصرية المتكررة…'
                : 'Replanning the drawing automatically to resolve repeated visual differences…',
          ),
          findsWidgets,
        );
        final stop = find.text(
          locale == 'ar' ? 'إيقاف توليد الصورة' : 'Stop image generation',
        );
        await tester.ensureVisible(stop);
        await tester.tap(stop);
        await tester.pumpAndSettle();
        expect(cubit.state.busy, false);
        reviewer.reviewPending!.complete(repairPlan());
        await tester.runAsync(() => work);
        await tester.pumpAndSettle();
        expect(cubit.state.document.encode(), before);
        expect(images.calls, 3);
        expect(cubit.state.document.boards.single.candidate, isNull);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        await cubit.close();
        await reviewer.close();
        await images.close();
      },
    );
  }
}
