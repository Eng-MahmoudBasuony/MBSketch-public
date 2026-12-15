// Run explicitly with MB_REPAIR_PROJECT, MB_REPAIR_REFERENCE and MB_REPAIR_OUTPUT.
// Writes a separate repaired copy; never overwrites app preferences or originals.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/reference_studio/domain/sessions/reference_cubit.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_document.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_scene_repair.dart';
import 'package:mbsketch/features/reference_studio/data/reference_vectorizer_io.dart';

import '../test/reference_studio_test.dart' as helpers;
import '../test/script_studio_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'repair a copied reference project without modifying its original',
    () async {
      final projectPath = Platform.environment['MB_REPAIR_PROJECT']!;
      final referencePath = Platform.environment['MB_REPAIR_REFERENCE']!;
      final output = Directory(Platform.environment['MB_REPAIR_OUTPUT']!);
      final originalText = File(projectPath).readAsStringSync();
      final source = DoodleProject.decode(originalText);
      final referenceText = File(referencePath).readAsStringSync();
      final document = ReferenceDocument.fromJson(jsonDecode(referenceText));
      final repo = helpers.MemoryReferenceRepository()..doc = document;
      final support = await Directory.systemTemp.createTemp(
        'reference-repair-',
      );
      addTearDown(() => support.delete(recursive: true));
      final c = ReferenceCubit(
        projectId: source.id,
        repository: repo,
        images: helpers.FakeImages(base64Decode(document.reference!)),
        planner: FakeStudioAi(),
        model: 'local-repair',
        vectorizer: LocalReferenceVectorizer(supportDirectory: support),
      );
      addTearDown(c.close);
      await c.load();
      final incoming = await c.prepareScenes(source.settings.size);
      expect(incoming, isNotNull, reason: c.state.message);
      final repaired = source.copyWith(
        scenes: applyReferenceSceneResults(source.scenes, [
          for (final scene in incoming!)
            Scene.fromJson({...scene.toJson(), referenceRepairKey: true}),
        ]),
      );
      expect(repaired.id, source.id);
      expect(repaired.scenes.map((s) => s.id), source.scenes.map((s) => s.id));
      for (var i = 0; i < source.scenes.length; i++) {
        final before = source.scenes[i], after = repaired.scenes[i];
        expect(
          after.graphics.map((g) => [g.id, g.duration, g.delay, g.rotation]),
          before.graphics.map((g) => [g.id, g.duration, g.delay, g.rotation]),
        );
        final a = after.toJson()..remove('Graphics'),
            b = before.toJson()..remove('Graphics');
        expect(a, b);
      }
      expect(repaired.settings.toJson(), source.settings.toJson());
      await output.create(recursive: true);
      for (final entry in {
        'original-project.mbsketch': originalText,
        'original-reference.json': referenceText,
        'repaired-project.mbsketch': repaired.encode(),
        'repaired-reference.json': c.state.document.encode(),
      }.entries) {
        final file = File('${output.path}/${entry.key}');
        if (await file.exists()) {
          throw StateError('Output exists: ${file.path}');
        }
        await file.writeAsString(entry.value, flush: true);
      }
      expect(File(projectPath).readAsStringSync(), originalText);
      expect(File(referencePath).readAsStringSync(), referenceText);
    },
    timeout: const Timeout(Duration(minutes: 10)),
  );
}
