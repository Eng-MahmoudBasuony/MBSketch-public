import 'dart:convert';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/output_variants/domain/use_cases/output_scene_snapshot.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_document.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_production.dart';
import 'package:mbsketch/features/technical_studio/domain/technical_board.dart';
import 'package:mbsketch/features/technical_studio/domain/composition/technical_board_composer.dart';
import 'package:mbsketch/features/technical_studio/domain/composition/technical_board_production.dart';
import 'package:mbsketch/features/video_director/domain/production/director_board_correction.dart';

import 'script_studio_test.dart' show FakeStudioAi;
import 'reference_production_test.dart' show ProductionImages;
import 'reference_studio_test.dart' show FakeVectorizer, png;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('native content correction carries current composition and preserves conditions without image generation', () async {
    final art = ArtworkStore(), ai = FakeStudioAi();
    final images = ProductionImages(await png(const Color(0xffffffff)));
    addTearDown(() async {
      await ai.close();
      await images.close();
      await art.dispose();
    });
    final visual = <String, dynamic>{
      'kind': 'file',
      'title': 'Local package',
      'filename': 'my_app/pubspec.yaml',
      'source': 'dependencies:\n  sample_ui:\n    path: ../sample_ui',
      'files': ['pubspec.yaml'],
      'annotations': [
        {'quote': 'path:', 'label': 'Manage dependencies manually'},
      ],
    };
    final composer = TechnicalBoardComposer(art);
    final scene = await composer.compose(
      TechnicalBoard.fromJson(visual),
      const Size(960, 540),
      active: () => true,
    );
    final source = DoodleProject(
      settings: const ProjectSettings(showBrand: false),
      scenes: [scene],
    );
    final preview = await OutputSceneSnapshot(art).capture(source, 0);
    final board = ReferenceBoard(
      id: 'native-condition',
      title: 'Local package',
      prompt: 'An older AI brief requested before/after diagnostics.',
      sourceScript: 'Without Pub, manually manage local dependencies.',
      narration: 'Without Pub, manually manage local dependencies.',
      image: base64Encode(preview),
      editableScene: scene,
      approved: true,
    );
    final before = board.toJson();
    ai.answers.add({
      'visual': {
        ...visual,
        'annotations': [
          {'quote': 'path:', 'label': 'Without Pub: manage dependencies'},
        ],
      },
    });
    final corrected =
        await DirectorBoardCorrection(
          ReferenceProduction(
            planner: ai,
            images: images,
            vectorizer: FakeVectorizer(),
            technical: TechnicalBoardProduction(ai, composer),
          ),
        ).revise(
          board: board,
          issues: ['Keep the without-Pub condition explicit.'],
          reference: preview,
          canvas: const Size(960, 540),
          model: 'test',
          direction: 'Preserve original meaning',
          providedSourceMaterial: '',
          active: () => true,
          progress: (_) {},
        );
    expect(board.toJson(), before);
    expect(corrected.board.id, board.id);
    expect(corrected.board.prompt, board.prompt);
    expect(corrected.board.narration, board.narration);
    expect(
      corrected.board.editableScene!.sourceJson[technicalBoardKey]['kind'],
      'file',
    );
    expect(
      corrected.scene.graphics
          .where((g) => g.text != null)
          .map((g) => g.text!.replaceAll(RegExp(r'\s+'), ' ')),
      contains('Without Pub: manage dependencies'),
    );
    expect(images.calls, 0);
    expect(images.regionCalls, 0);
    final request = jsonDecode(ai.prompts.single);
    final direction = jsonDecode(request['visualDirection']);
    expect(direction['currentNativeComposition']['kind'], 'file');
    expect(
      direction['nativeRevisionContract'],
      contains('Preserve every condition'),
    );
  });
}
