import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_document.dart';
import 'package:mbsketch/features/reference_studio/domain/sessions/reference_cubit.dart';
import 'package:mbsketch/features/reference_studio/presentation/reference_editor/reference_dialog.dart';
import 'package:mbsketch/l10n/app_strings.dart';

import 'reference_studio_test.dart' as helpers;
import 'script_studio_test.dart' show FakeStudioAi;

void main() {
  testWidgets(
    'Arabic reference actions and close label remain reachable with large text in a short window',
    (tester) async {
      tester.view.physicalSize = const Size(420, 360);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final bytes = (await tester.runAsync(
        () => helpers.png(const Color(0xff222222)),
      ))!;
      final image = base64Encode(bytes);
      final repository = helpers.MemoryReferenceRepository()
        ..doc = ReferenceDocument(
          reference: image,
          boards: [
            ReferenceBoard(
              id: 'one',
              title: 'مشهد',
              prompt: 'مثال',
              approved: true,
              image: image,
            ),
          ],
        );
      final planner = FakeStudioAi();
      addTearDown(planner.close);
      final cubit = ReferenceCubit(
        projectId: 'test',
        repository: repository,
        planner: planner,
        images: helpers.FakeImages(bytes),
        model: 'test',
      );
      addTearDown(cubit.close);

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.6)),
            child: child!,
          ),
          home: ReferenceDialog(cubit: cubit, canvas: const Size(960, 540)),
        ),
      );
      await tester.pumpAndSettle();
      final context = tester.element(find.byType(ReferenceDialog));
      expect(Directionality.of(context), TextDirection.rtl);
      expect(
        find.byTooltip(MaterialLocalizations.of(context).closeButtonTooltip),
        findsOneWidget,
      );
      final advanced = find.text(context.l10n.advancedAdjustments);
      await tester.ensureVisible(advanced);
      await tester.tap(advanced);
      await tester.pumpAndSettle();
      expect(
        find.text(context.l10n.repairUpdateApprovedArtwork),
        findsOneWidget,
      );
      await cubit.clearDraft();
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('reference-action-message')),
        findsOneWidget,
      );
      final prepare = find.text(context.l10n.prepareAddApprovedScenes);
      await tester.ensureVisible(prepare);
      await tester.pumpAndSettle();
      expect(prepare.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
