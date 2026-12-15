import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/generation/domain/studio_design.dart';
import 'package:mbsketch/features/design_profiles/data/default_design_profile.dart';
import 'package:mbsketch/features/design_profiles/domain/design_profile.dart';
import 'package:mbsketch/features/design_profiles/domain/generation/profile_ai_generation.dart';
import 'package:mbsketch/features/design_profiles/presentation/profiles/design_profiles_cubit.dart';
import 'package:mbsketch/features/design_profiles/presentation/profiles/design_profiles_dialog.dart';
import 'package:mbsketch/features/design_profiles/presentation/profiles/design_profiles_route.dart';
import 'package:mbsketch/features/reference_studio/data/reference_image_ai_io.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_document.dart';
import 'package:mbsketch/features/reference_studio/domain/sessions/reference_cubit.dart';

import 'design_profile_ai_test.dart' show ProfileAi;
import 'design_profiles_test.dart' show MemoryProfiles, profile, profilePng;
import 'reference_image_auth_test.dart' show RecoveryRpc;
import 'reference_studio_test.dart' show MemoryReferenceRepository, FakeImages;
import 'script_studio_test.dart' show FakeStudioAi;

// Normalized through the production importer from the four owner-supplied
// style images. Changing a bundled reference requires deliberate acceptance.
const referenceHashes = [
  'fc5c5595ffa02c7a62f6325f495559821113ee0301603d432edbfe4612b70285',
  '5ba595e3062fbb80ac200cd218d4a563e7cd82b5884c2d9d920b7cebdec3e554',
  '069db0f2f93b158e103b0b13c38cfc45010e790d06e50f966c6519786ec53a85',
  'f11af90ef5ee6927c071980a2a4b0bf55b5d18fa292ded234e19835dd27bea4f',
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('fresh visual handoff keeps four Default references while saved manual sessions retain their own state', () async {
    final preset = await loadDefaultDesignProfile();
    final planner = FakeStudioAi();
    final fresh = ReferenceCubit(
      projectId: 'fresh',
      repository: MemoryReferenceRepository(),
      images: FakeImages(profilePng()),
      planner: planner,
      model: 'test',
      initialProfile: preset,
      initialTechnicalStyle: true,
    );
    try {
      await fresh.load();
      expect(
        fresh.state.document.profile!.references.map((r) => r.digest),
        referenceHashes,
      );
      expect(
        fresh.state.document.reference,
        base64Encode(preset.references.first.png),
      );
      expect(fresh.state.document.technicalStyle, false);
    } finally {
      await fresh.close();
    }
    final saved = ReferenceDocument(
      script: 'Manual input',
      reference: base64Encode(profilePng()),
      referenceName: 'Manual style',
      technicalStyle: true,
      boards: [
        ReferenceBoard(
          id: 'approved-manual',
          title: 'Approved manual',
          prompt: 'Original brief',
          image: base64Encode(profilePng()),
          approved: true,
        ),
      ],
    );
    final repository = MemoryReferenceRepository()..doc = saved;
    final restored = ReferenceCubit(
      projectId: 'saved',
      repository: repository,
      images: FakeImages(profilePng()),
      planner: planner,
      model: 'test',
      initialProfile: preset,
    );
    try {
      await restored.load();
      expect(restored.state.document.toJson(), saved.toJson());
      expect(repository.doc!.toJson(), saved.toJson());
    } finally {
      await restored.close();
      await planner.close();
    }
  });
  testWidgets(
    'pending or unavailable bundled assets never block the saved catalog',
    (tester) async {
      final store = MemoryProfiles()..values = [profile()];
      final catalog = DesignProfilesCubit(store);
      final preset = Completer<DesignProfile>();
      await catalog.load();
      await tester.pumpWidget(
        MaterialApp(
          home: DesignProfilesDialog(
            catalog: catalog,
            design: const StudioDesign(),
            defaultProfile: preset.future,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Profile'), findsOneWidget);
      expect(find.byIcon(Icons.edit_outlined), findsOneWidget);
      expect(store.writes, 0);
      preset.completeError(const FormatException('Missing bundled asset'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Could not load the built-in style. Your saved profiles are still available.',
        ),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.edit_outlined), findsOneWidget);
      expect(store.values.single.name, 'Profile');
      expect(store.writes, 0);
      await tester.pumpWidget(const SizedBox());
      await catalog.close();
    },
  );
  test('bundled default retains all four owner style references as a portable immutable snapshot', () async {
    final preset = await loadDefaultDesignProfile();
    expect(preset.id, defaultDesignProfileId);
    expect(preset.references.map((r) => r.digest), referenceHashes);
    expect(preset.referenceBytes, lessThan(designReferenceSetByteLimit));
    expect(preset.design.titleLanguages.english.name, 'Kalam');
    final restored = DesignProfile.fromJson(
      jsonDecode(jsonEncode(preset.toJson())),
    );
    expect(restored.artworkKey, preset.artworkKey);
    expect(restored.references.map((r) => r.digest), referenceHashes);
    expect(
      preset.references.every((r) => r.note.startsWith('Style only:')),
      true,
    );
    expect(preset.direction, contains('Never reproduce reference subjects'));
  });
  test('selecting default forwards every ordered image through JSON and native-image transports', () async {
    final preset = await loadDefaultDesignProfile();
    final ai = ProfileAi()..answers.add({'answer': 'ok'});
    try {
      await generateProfileJson(
        ai,
        profile: preset,
        instructions: 'Plan',
        prompt: '{}',
        schema: {'type': 'object'},
        model: 'test',
        effort: 'low',
      );
      expect(ai.references.single, preset.references.map((r) => r.png));
      expect(ai.efforts.single, 'low');
      expect(ai.prompts.single, contains('File structure explanation style'));
    } finally {
      await ai.close();
    }
    final rpc = RecoveryRpc(profilePng(), ['success']);
    final images = CodexReferenceImageAi(rpc, home: Directory.systemTemp);
    try {
      await images.generateReferences(
        model: 'test',
        prompt: 'Draw an original subject',
        references: [for (final r in preset.references) r.png],
      );
      final input =
          rpc.calls.lastWhere((c) => c.$1 == 'turn/start').$2['input'] as List;
      expect(input.length, 5);
      for (var i = 0; i < 4; i++) {
        expect(
          input[i + 1]['url'],
          'data:image/png;base64,${base64Encode(preset.references[i].png)}',
        );
      }
    } finally {
      await images.close();
    }
  });
  for (final locale in ['en', 'ar']) {
    testWidgets(
      'default selection and custom copies preserve saved catalog and original references in $locale',
      (tester) async {
        final original = profile();
        final store = MemoryProfiles()..values = [original];
        DesignProfile? selected;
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
        Future<void> settle() async {
          await tester.pump();
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 80)),
          );
          await tester.pumpAndSettle();
        }

        final label = locale == 'ar' ? 'الافتراضي' : 'Default';
        await tester.tap(find.text('Open'));
        await settle();
        await tester.tap(find.text(label));
        await settle();
        expect(selected!.references.map((r) => r.digest), referenceHashes);
        expect(store.writes, 0);
        expect(store.values.single.toJson(), original.toJson());
        await tester.tap(find.text('Open'));
        await settle();
        await tester.tap(find.byIcon(Icons.copy_outlined));
        await settle();
        await tester.enterText(find.byType(TextField).first, 'My default copy');
        final note = find.byType(TextFormField).first;
        await tester.ensureVisible(note);
        await tester.enterText(note, 'My own reference note');
        await tester.tap(find.text(locale == 'ar' ? 'حفظ' : 'Save'));
        await settle();
        expect(store.values.length, 2);
        expect(store.values.first.toJson(), original.toJson());
        final copy = store.values.last;
        expect(copy.id, isNot(defaultDesignProfileId));
        expect(copy.name, 'My default copy');
        expect(copy.references.first.note, 'My own reference note');
        expect(copy.references.map((r) => r.digest), referenceHashes);
        final fresh = await tester.runAsync(loadDefaultDesignProfile);
        expect(fresh!.references.first.note, isNot('My own reference note'));
        expect(fresh.references.map((r) => r.digest), referenceHashes);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
