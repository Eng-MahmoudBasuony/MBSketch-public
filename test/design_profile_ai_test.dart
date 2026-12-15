import 'dart:convert';

import 'profile_visual_review_fixture.dart';

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/features/script_studio/domain/use_cases/script_scene_result_operation.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/design_profiles/domain/design_profile.dart';
import 'package:mbsketch/features/design_profiles/domain/project_design_profiles.dart';
import 'package:mbsketch/features/script_studio/domain/sessions/studio_cubit.dart';
import 'package:mbsketch/features/script_studio/domain/studio_document.dart';
import 'package:mbsketch/core/generation/contracts/studio_ai.dart';
import 'package:mbsketch/features/script_studio/data/studio_ai_io.dart';
import 'package:mbsketch/features/reference_studio/domain/sessions/reference_cubit.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_document.dart';
import 'package:mbsketch/core/generation/contracts/reference_image_ai.dart';
import 'package:mbsketch/features/reference_studio/data/reference_image_ai_io.dart';

import 'design_profiles_test.dart' show profile, profilePng;
import 'script_studio_test.dart';
import 'script_studio_rpc_test.dart' show FakeRpc;
import 'reference_image_auth_test.dart' show RecoveryRpc;
import 'reference_studio_test.dart'
    show png, MemoryReferenceRepository, FakeImages;

class ProfileAi extends FakeStudioAi implements ReferenceStudioAi {
  final references = <List<Uint8List>>[];
  final efforts = <String>[];
  @override
  Future<Map<String, dynamic>> generateReferences({
    required String instructions,
    required String prompt,
    required Map<String, dynamic> schema,
    required String model,
    required List<Uint8List> images,
    String effort = '',
  }) {
    if (schema['properties'] is Map &&
        (schema['properties'] as Map).containsKey('referenceRoles')) {
      final payload = jsonDecode(prompt) as Map;
      return Future.value(
        passingProfileReview(
          (payload['styleReferencesInOrder'] as List).length,
        ),
      );
    }
    references.add(images);
    efforts.add(effort);
    return generate(
      instructions: instructions,
      prompt: prompt,
      schema: schema,
      model: model,
      effort: effort,
    );
  }
}

class ProfileImages extends FakeImages implements MultiReferenceImageAi {
  ProfileImages(super.output);
  final sets = <List<Uint8List>>[];
  @override
  Future<Uint8List> generateReferences({
    required String model,
    required String prompt,
    required List<Uint8List> references,
    Uint8List? target,
  }) {
    sets.add(references);
    return generate(
      model: model,
      prompt: prompt,
      reference: references.first,
      target: target,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('multi-image JSON transport keeps ordered separate images and reasoning effort; ordinary requests remain text-only', () async {
    final rpc = FakeRpc();
    final ai = LocalStudioAi(rpc);
    final first = profilePng(), second = await png(const Color(0xff367c48));
    await ai.generateReferences(
      instructions: 'Draw',
      prompt: '{}',
      schema: {'type': 'object'},
      model: 'test',
      images: [first, second],
      effort: 'high',
    );
    final call = rpc.calls.lastWhere((c) => c.$1 == 'turn/start').$2;
    expect(call['effort'], 'high');
    final input = call['input'] as List;
    expect(input.length, 3);
    expect(input[1]['url'], 'data:image/png;base64,${base64Encode(first)}');
    expect(input[2]['url'], 'data:image/png;base64,${base64Encode(second)}');
    await ai.generate(
      instructions: 'Plan',
      prompt: '{}',
      schema: {},
      model: 'test',
    );
    expect(
      (rpc.calls.lastWhere((c) => c.$1 == 'turn/start').$2['input'] as List)
          .length,
      1,
    );
    await ai.close();
  });
  test('native image transport preserves all style images and puts edit target last', () async {
    final output = await png(const Color(0xff367c48));
    final rpc = RecoveryRpc(output, ['success']);
    final ai = CodexReferenceImageAi(rpc, home: Directory.systemTemp);
    final first = profilePng(), second = await png(const Color(0xff367c48));
    final result = await ai.generateReferences(
      model: 'test',
      prompt: 'Draw',
      references: [first, second],
      target: output,
    );
    expect(result, output);
    final input =
        rpc.calls.lastWhere((c) => c.$1 == 'turn/start').$2['input'] as List;
    expect(input.length, 4);
    expect(input[1]['url'], 'data:image/png;base64,${base64Encode(first)}');
    expect(input[2]['url'], 'data:image/png;base64,${base64Encode(second)}');
    expect(input.last['url'], 'data:image/png;base64,${base64Encode(output)}');
    await ai.close();
  });
  test('new profile planning and redraw attach references; later selection cannot mutate current approved drawings or references', () async {
    final repo = MemoryStudioRepository()..approved = [sampleAsset()];
    final ai = ProfileAi()
      ..answers.addAll([planJson(), drawingJson(), drawingJson()]);
    final art = ArtworkStore();
    final cubit = StudioCubit(
      repository: repo,
      ai: ai,
      projectId: 'p',
      size: const Size(960, 540),
      artworks: art,
    );
    addTearDown(() async {
      await cubit.close();
      await art.dispose();
    });
    await cubit.load();
    final p = profile();
    await cubit.setProfile(p);
    await cubit.plan('Back up files safely.', '');
    await cubit.generateScene();
    expect(cubit.state.document.assets.length, 1);
    final asset = cubit.state.document.assets.values.single;
    expect(asset.artworkKey, p.artworkKey);
    expect(asset.id, isNot(sampleAsset().id));
    expect(StudioAsset.fromJson(asset.toJson()).id, asset.id);
    final before = jsonEncode(
      cubit.state.document.scenes.map((s) => s.toJson()).toList(),
    );
    await cubit.setProfile(p.copyWith(direction: 'A new identity'));
    expect(
      jsonEncode(cubit.state.document.scenes.map((s) => s.toJson()).toList()),
      before,
    );
    expect(cubit.state.document.drawingProfile!.artworkKey, p.artworkKey);
    await cubit.redrawElement(0, 'Keep shape');
    expect(ai.references.length, 3);
    expect(ai.prompts.last, contains('Thin ink'));
    expect(ai.prompts.last, isNot(contains('A new identity')));
    expect(ai.efforts, everyElement('low'));
  });
  test('selecting a future profile retains unrelated saved draft assets and approvals', () async {
    final asset = sampleAsset();
    final scene = StudioScene(
      title: 'Manual text',
      narration: 'Original',
      visual: 'Text',
      elements: [StudioElement.fromJson(elementJson(kind: 'text'))],
    );
    final repository = MemoryStudioRepository()
      ..draft = StudioDocument(
        script: 'Original',
        scenes: [scene],
        assets: {asset.id: asset},
        approved: {scene.id},
      );
    final ai = ProfileAi();
    final artworks = ArtworkStore();
    final cubit = StudioCubit(
      repository: repository,
      ai: ai,
      projectId: 'p',
      size: const Size(960, 540),
      artworks: artworks,
    );
    await cubit.load();
    final before = cubit.state.document.toJson();
    await cubit.setProfile(profile());
    expect(
      cubit.state.document.assets.keys,
      (before['assets'] as List).map((a) => a['id']),
    );
    expect(cubit.state.document.approved, {scene.id});
    expect(cubit.state.document.script, 'Original');
    expect(ai.prompts, isEmpty);
    await cubit.close();
    await artworks.dispose();
  });
  test('text-only provider refuses reference generation and retains the complete previous draft', () async {
    final repo = MemoryStudioRepository()
      ..draft = StudioDocument(script: 'Original');
    final art = ArtworkStore();
    final ai = FakeStudioAi();
    final cubit = StudioCubit(
      repository: repo,
      ai: ai,
      projectId: 'p',
      size: const Size(960, 540),
      artworks: art,
    );
    await cubit.load();
    await cubit.setProfile(profile());
    await cubit.plan('New script', '');
    expect(cubit.state.document.script, 'Original');
    expect(ai.prompts, isEmpty);
    expect(cubit.state.message, contains('cannot send multiple'));
    await cubit.close();
    await art.dispose();
  });
  test('profile snapshots pack once, survive project round trip/catalog deletion and undo while manual artwork remains exact', () async {
    final art = ArtworkStore();
    final original = DoodleProject(
      id: 'p',
      sourceJson: {
        'Unknown': {'keep': true},
      },
      scenes: [
        Scene(
          id: 'manual',
          graphics: [
            Graphic(
              id: 'manual-g',
              text: 'نص يدوي',
              fontSize: 37,
              duration: 7,
              x: 41,
            ),
          ],
        ),
      ],
    );
    final editor = EditorCubit(art, project: original);
    final p = profile();
    final a = sampleAsset();
    final doc = StudioDocument(
      design: p.design,
      plannedStyle: p.design.style,
      plannedProfile: p,
      scenes: [
        StudioScene(
          title: 'New',
          narration: 'Original',
          visual: 'Cloud',
          elements: [a.element.withAsset(a.id)],
        ),
      ],
      assets: {a.id: a},
    );
    final scene = doc.buildScene(doc.scenes.single, const Size(960, 540));
    expect(
      ScriptSceneResultOperation(editor)
          .apply([scene], projectId: 'p', isOpen: true),
      true,
    );
    final saved = editor.state.project;
    expect(
      jsonEncode(saved.scenes.first.toJson()),
      jsonEncode(original.scenes.first.toJson()),
    );
    expect((saved.sourceJson[projectDesignProfilesKey] as Map).length, 1);
    final reopened = DoodleProject.decode(saved.encode());
    expect(
      sceneDesignProfile(reopened, reopened.scenes.last)!.references.single.png,
      p.references.single.png,
    );
    expect(reopened.sourceJson['Unknown'], original.sourceJson['Unknown']);
    editor.undo();
    expect(editor.state.project, original);
    editor.redo();
    expect(editor.state.project, saved);
    await editor.close();
    await art.dispose();
  });
  test('a standalone template carries its profile into an independent project without catalog/source access', () async {
    final p = profile();
    final inline = Scene(
      id: 'template-source',
      graphics: [Graphic(id: 'g', text: 'يدوي', duration: 4)],
      sourceJson: {
        'Unknown': 'keep',
        'MBSketchStudio': {'designProfile': p.toJson()},
      },
    );
    final source = embedSceneDesignProfiles(DoodleProject(id: 'source'), [
      inline,
    ]);
    final template = Scene.fromJson(
      portableDesignProfileScene(source, source.scenes.single).toJson(),
    );
    expect(template.sourceJson['Unknown'], 'keep');
    final art = ArtworkStore();
    final editor = EditorCubit(art, project: DoodleProject(id: 'destination'));
    editor.addScene(template: template);
    final imported = DoodleProject.decode(editor.state.project.encode());
    expect(
      sceneDesignProfile(imported, imported.scenes.last)!.references.single.png,
      p.references.single.png,
    );
    expect(imported.scenes.last.graphics.single.duration, 4);
    expect(imported.scenes.last.graphics.single.text, 'يدوي');
    expect((imported.sourceJson[projectDesignProfilesKey] as Map).length, 1);
    editor.undo();
    expect(editor.state.project.id, 'destination');
    expect(editor.state.project.scenes.length, 1);
    await editor.close();
    await art.dispose();
  });
  test('visual plans freeze their reference group; later profile changes preserve approved boards', () async {
    final images = ProfileImages(await png(const Color(0xff2874a6)));
    final planner = ProfileAi();
    final repository = MemoryReferenceRepository();
    final cubit = ReferenceCubit(
      projectId: 'p',
      repository: repository,
      images: images,
      planner: planner,
      model: 'test-model',
    );
    await cubit.load();
    final p = profile().copyWith(
      references: [
        ...profile().references,
        DesignReference(
          name: 'Second',
          png: await png(const Color(0xff367c48)),
        ),
      ],
    );
    await cubit.setProfile(p);
    planner.answers.add({
      'scenes': [
        {'title': 'One', 'prompt': 'Cloud'},
      ],
    });
    await cubit.plan('Explain cloud backup');
    final board = cubit.state.document.boards.single;
    await cubit.setProfile(p.copyWith(direction: 'Another direction'));
    await cubit.generate(board.id, '');
    expect(images.sets.single.length, 2);
    final restored = ReferenceDocument.fromJson(cubit.state.document.toJson());
    expect(restored.boards.single.profile!.direction, 'Thin ink');
    await cubit.close();
    await planner.close();
  });
}
