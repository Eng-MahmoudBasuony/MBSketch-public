import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/design_profiles/presentation/profiles/design_profile_draft_cubit.dart';
import 'package:mbsketch/features/design_profiles/domain/design_profile.dart';
import 'package:mbsketch/features/design_profiles/presentation/profiles/design_profiles_dialog.dart';
import 'package:mbsketch/core/generation/domain/studio_design.dart';

import 'design_profiles_test.dart' show profile, profilePng, MemoryProfiles;

Future<void> settleProfiles(WidgetTester tester) async {
  await tester.pump();
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 40)),
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('reference note edits reuse immutable decoded bytes and cancel never touches the source', () async {
    final original = profile();
    final draft = DesignProfileDraftCubit(original);
    draft.note(0, 'New annotation');
    expect(
      identical(
        draft.state.profile.references.single.png,
        original.references.single.png,
      ),
      true,
    );
    expect(original.references.single.note, 'Line treatment');
    expect(draft.update(name: ''), false);
    expect(draft.state.profile.name, original.name);
    await draft.close();
  });
  test('import normalizes real pixels, rejects duplicates/corruption, and keeps complete previous draft', () async {
    final original = DesignProfile(id: 'p', name: 'Draft');
    final draft = DesignProfileDraftCubit(original);
    await draft.add('Image', profilePng());
    expect(draft.state.failed, false);
    expect(draft.state.profile.references.length, 1);
    final saved = jsonEncode(draft.state.profile.toJson());
    await draft.add('Duplicate', profilePng());
    expect(draft.state.failed, true);
    expect(jsonEncode(draft.state.profile.toJson()), saved);
    await draft.add('Broken', base64Decode('AAAA'));
    expect(jsonEncode(draft.state.profile.toJson()), saved);
    await draft.close();
  });
  for (final locale in ['en', 'ar']) {
    testWidgets(
      'catalog edit cancel, rename save and use snapshot work in $locale',
      (tester) async {
        final store = MemoryProfiles()..values = [profile()];
        DesignProfile? selected;
        tester.view.physicalSize = locale == 'ar'
            ? const Size(480, 900)
            : const Size(1000, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          MaterialApp(
            locale: Locale(locale),
            supportedLocales: const [Locale('en'), Locale('ar')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            theme: ThemeData(
              brightness: locale == 'ar' ? Brightness.dark : Brightness.light,
            ),
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () async {
                    selected = await showDesignProfiles(
                      context,
                      const StudioDesign(),
                      store: store,
                    );
                  },
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await settleProfiles(tester);
        await tester.tap(find.byIcon(Icons.edit_outlined));
        await settleProfiles(tester);
        await tester.enterText(find.byType(TextField).first, 'Discarded name');
        await tester.tap(find.text(locale == 'ar' ? 'إلغاء' : 'Cancel'));
        await settleProfiles(tester);
        expect(store.writes, 0);
        expect(store.values.single.name, 'Profile');
        await tester.tap(find.byIcon(Icons.edit_outlined));
        await settleProfiles(tester);
        await tester.enterText(find.byType(TextField).first, 'Renamed');
        store.failWrite = true;
        await tester.tap(find.text(locale == 'ar' ? 'حفظ' : 'Save'));
        await settleProfiles(tester);
        expect(store.values.single.name, 'Profile');
        expect(find.byType(TextField), findsWidgets);
        expect(
          (tester.widget<TextField>(find.byType(TextField).first))
              .controller!
              .text,
          'Renamed',
        );
        store.failWrite = false;
        await tester.tap(find.text(locale == 'ar' ? 'حفظ' : 'Save'));
        await settleProfiles(tester);
        expect(store.values.single.name, 'Renamed');
        await tester.tap(find.text('Renamed'));
        await settleProfiles(tester);
        expect(selected!.name, 'Renamed');
        expect(selected!.references.single.png, profilePng());
        expect(tester.takeException(), isNull);
      },
    );
  }
}
