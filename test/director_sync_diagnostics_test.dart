import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/application/editor_cubit.dart';
import 'package:mbsketch/core/media/application/waveform_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/script_studio/application/studio_cubit.dart';
import 'package:mbsketch/features/video_director/application/project_director_tools.dart';
import 'package:mbsketch/features/video_director/domain/director_protocol.dart';

import 'scene_sync_cubit_test.dart' show FakeSpeech;
import 'script_studio_test.dart' show MemoryStudioRepository;
import 'video_director_project_audio_test.dart' show voice;
import 'video_director_tools_test.dart' show LinkedAi;

class _ShortPhraseAi extends LinkedAi {
  @override
  Future<Map<String, dynamic>> generateVisual({
    required String instructions,
    required String prompt,
    required Map<String, dynamic> schema,
    required String model,
    required Uint8List image,
  }) async {
    final result = await super.generateVisual(
      instructions: instructions,
      prompt: prompt,
      schema: schema,
      model: model,
      image: image,
    );
    for (final link in result['links'] as List) {
      link['lastWord'] = 0;
    }
    return result;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final manyWarnings in [false, true]) {
    test('director reports actual scheduling issues without changing source or pinned timing', () async {
      const svg =
          '<svg width="50" height="50"><path d="M5 5 L45 45" stroke="black" fill="none"/></svg>';
      final source = DoodleProject(
        settings: const ProjectSettings(showBrand: false),
        scenes: [
          Scene(
            id: 'scene',
            holdDuration: 1,
            graphics: [
              if (manyWarnings)
                for (var i = 0; i < 28; i++)
                  Graphic(id: 'support-$i', svg: svg, duration: 1),
              Graphic(
                id: 'pinned',
                svg: svg,
                locked: true,
                delay: 2,
                duration: 1,
              ),
              Graphic(id: 'next', svg: svg, x: 100, duration: 1),
            ],
            audioClips: [voice('narration', 0, 4)],
          ),
        ],
      );
      final art = ArtworkStore(), ai = _ShortPhraseAi();
      final editor = EditorCubit(art, project: source);
      final studio = StudioCubit(
        repository: MemoryStudioRepository(),
        ai: ai,
        projectId: source.id,
        size: source.settings.size,
        artworks: art,
      );
      try {
        await editor.rebuild();
        await studio.load();
        final tools = ProjectDirectorTools(
          editor: editor,
          studio: studio,
          speech: FakeSpeech(),
          waveforms: WaveformRepository(),
          save: () async => true,
          export: () async {},
        );
        final before = jsonEncode(source.toJson());
        final result = (await tools.execute(
          DirectorCommand('', 'synchronize_scene', {
            'sceneId': 'scene',
            'script': '',
          }),
          tools.captureVersion(),
          () => true,
          (_) {},
        )).data;
        expect(result['ok'], false);
        expect(result['reason'], 'synchronization_needs_review');
        final diagnostic = result['synchronizationValidation'] as Map;
        expect(diagnostic['scheduleValid'], false);
        expect(diagnostic['canApply'], false);
        final issues = diagnostic['issues'] as List;
        expect(diagnostic['issueCount'], greaterThanOrEqualTo(issues.length));
        expect(diagnostic['blockingIssueCount'], greaterThan(0));
        expect(issues.first['blocking'], true);
        expect(issues.length, lessThanOrEqualTo(20));
        if (manyWarnings) {
          expect(diagnostic['issueCount'], greaterThan(20));
        }
        expect(
          (diagnostic['issues'] as List).any(
            (i) => i['blocking'] == true && i['graphicId'] == 'pinned',
          ),
          true,
        );
        expect(jsonEncode(editor.state.project.toJson()), before);
        expect(
          directorInstructions,
          contains('not evidence that the recording needs user confirmation'),
        );
      } finally {
        await studio.close();
        await editor.close();
        await art.dispose();
      }
    });
  }
}
