import 'package:mbsketch/features/video_director/application/use_cases/director_spend_operation.dart';
import 'package:mbsketch/features/video_director/domain/director_spend.dart';
import 'package:mbsketch/features/video_director/data/director_spend_io.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/application/editor_cubit.dart';
import 'package:mbsketch/core/media/application/waveform_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/document/domain/scene_audio_rules.dart';
import 'package:mbsketch/core/rendering/audio_timeline.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/features/reference_studio/application/reference_production.dart';
import 'package:mbsketch/features/script_studio/application/studio_cubit.dart';
import 'package:mbsketch/features/video_director/application/project_director_tools.dart';
import 'package:mbsketch/features/video_director/application/director_story_planner.dart';
import 'package:mbsketch/features/video_director/application/director_separation_review.dart';
import 'package:mbsketch/features/video_director/domain/director_protocol.dart';
import 'package:mbsketch/features/video_director/domain/director_reference.dart';
import 'package:mbsketch/features/video_director/domain/director_storyboard.dart';
import 'package:mbsketch/features/video_director/domain/director_automatic_scope.dart';
import 'package:mbsketch/features/video_director/data/director_backup.dart';
import 'package:mbsketch/features/video_director/data/director_backup_io.dart';
import 'package:mbsketch/features/video_director/domain/director_project_audio.dart';
import 'package:mbsketch/features/video_director/domain/director_preparation.dart';
import 'package:mbsketch/features/video_director/domain/director_example_qualification.dart';
import 'package:mbsketch/features/video_director/application/director_example_qualification.dart';
import 'package:mbsketch/features/scene_sync/domain/sync_document.dart';

import 'package:mbsketch/features/technical_studio/domain/technical_board.dart';

import 'reference_production_test.dart' show ProductionImages;
import 'reference_region_revision_test.dart'
    show RevisionImages, ExactRevisionVectorizer;
import 'reference_studio_test.dart' show FakeVectorizer, png;
import 'scene_sync_cubit_test.dart' show FakeSpeech;
import 'script_studio_test.dart' show MemoryStudioRepository;
import 'video_director_project_audio_test.dart' show voice;
import 'video_director_tools_test.dart'
    show LinkedAi, settleEditor, referenceStyleApproval;

Map<String, dynamic> story() => {
  'boards': <Map<String, dynamic>>[
    {
      'key': 'overview',
      'title': 'الخريطة الرئيسية',
      'prompt': 'A real folder structure',
      'role': 'overview',
    },
    {
      'key': 'local',
      'title': 'Path',
      'prompt': 'The application using local package code',
      'role': 'detail',
    },
  ],
  'scenes': [
    {'board': 'overview', 'focus': 'Path', 'firstWord': 0, 'lastWord': 0},
    {'board': 'local', 'focus': '', 'firstWord': 1, 'lastWord': 2},
    {
      'board': 'overview',
      'focus': 'Local development',
      'firstWord': 3,
      'lastWord': 3,
    },
  ],
  'corrections': [
    {'word': 0, 'text': 'Path', 'reason': 'Technical term in context'},
  ],
};

class Backup implements DirectorBackupStore {
  DoodleProject? original;
  bool fail = false;
  Completer<void>? gate;
  @override
  Future<String> write(DoodleProject project) async {
    original = project;
    await gate?.future;
    if (fail) throw const FileSystemException('disk unavailable');
    return '/original.mbsketch';
  }
}

class PreparationMemory implements DirectorPreparationRepository {
  DirectorPreparation? saved;
  bool failWrites = false;
  @override
  Future<DirectorPreparation?> read(String projectId) async =>
      saved == null ? null : DirectorPreparation.fromJson(saved!.toJson());
  @override
  Future<void> write(
    String projectId,
    DirectorPreparation preparation, {
    required bool Function() active,
  }) async {
    if (failWrites) {
      throw const FileSystemException('Controlled checkpoint failure');
    }
    if (active()) saved = DirectorPreparation.fromJson(preparation.toJson());
  }
}

class ResumableLinkedAi extends LinkedAi {
  bool failSpeechLinks = false;
  int explicitReviewRejections = 0;
  bool qualifyStructure = false, malformedQualificationLedger = false;
  @override
  Future<Map<String, dynamic>> generateVisual({
    required String instructions,
    required String prompt,
    required Map<String, dynamic> schema,
    required String model,
    required Uint8List image,
  }) {
    final request = jsonDecode(prompt) as Map;
    if (qualifyStructure &&
        (schema['properties'] as Map).containsKey('reviewedGraphicIds') &&
        (request['elements'] as List).any(
          (g) => (g['id'] as String).startsWith('overview-'),
        ) &&
        !(request['elements'] as List).any(
          (g) =>
              g['name'] == directorFileStructureExampleEnglish ||
              g['name'] == directorFileStructureExampleArabic,
        )) {
      final ids = [for (final g in request['elements']) g['id']];
      return Future.value({
        'approved': false,
        'referenceStyle': referenceStyleApproval,
        'reviewedGraphicIds': ids,
        'issues': [
          'The plausible file structure requires an explicit visible qualifier.',
        ],
        'content': {
          'claims': [
            {
              'graphicId': ids.first,
              'text': 'Illustrative file structure',
              'kind': 'illustrative_file_structure',
              'basis': 'unsupported',
              'evidence': 'No visible qualifier.',
            },
          ],
          'noClaimGraphicIds': malformedQualificationLedger
              ? ids
              : ids.skip(1).toList(),
        },
      });
    }
    if ((schema['properties'] as Map).containsKey('reviewedGraphicIds') &&
        explicitReviewRejections > 0) {
      explicitReviewRejections--;
      return Future.value({
        'approved': false,
        'referenceStyle': referenceStyleApproval,
        'reviewedGraphicIds': [for (final g in request['elements']) g['id']],
        'issues': [
          'Remove the unsupported publication assertion from the artwork.',
        ],
        'content': {
          'claims': [
            {
              'graphicId': request['elements'][0]['id'],
              'text': 'Published in a registry',
              'basis': 'unsupported',
              'evidence': 'Absent from the narration.',
            },
          ],
          'noClaimGraphicIds': [
            for (final g in (request['elements'] as List).skip(1)) g['id'],
          ],
        },
      });
    }
    if (failSpeechLinks &&
        request['words'] is List &&
        request['elements'] is List) {
      throw const FormatException(
        'Controlled speech-link failure after reviewed preparation',
      );
    }
    return super.generateVisual(
      instructions: instructions,
      prompt: prompt,
      schema: schema,
      model: model,
      image: image,
    );
  }
}

class RegionReviewAi extends LinkedAi {
  bool rejectAlways = false;
  int reviews = 0;
  @override
  Future<Map<String, dynamic>> generateVisual({
    required String instructions,
    required String prompt,
    required Map<String, dynamic> schema,
    required String model,
    required Uint8List image,
  }) {
    if ((schema['properties'] as Map).containsKey('reviewedPartIds')) {
      final request = jsonDecode(prompt) as Map;
      reviews++;
      if (rejectAlways || reviews == 1) {
        return Future.value({
          'approved': false,
          'reviewedPartIds': [for (final p in request['parts']) p['id']],
          'issues': [
            'A physical panel shell, essential heading and caption must stay together.',
          ],
        });
      }
    }
    return super.generateVisual(
      instructions: instructions,
      prompt: prompt,
      schema: schema,
      model: model,
      image: image,
    );
  }
}

class PerBoardStyleAi extends LinkedAi {
  final rejectedBoards = <String>{};
  final reviewedBoards = <String, int>{};
  @override
  Future<Map<String, dynamic>> generateVisual({
    required String instructions,
    required String prompt,
    required Map<String, dynamic> schema,
    required String model,
    required Uint8List image,
  }) async {
    if ((schema['properties'] as Map).containsKey('reviewedGraphicIds')) {
      final input = jsonDecode(prompt) as Map;
      final ids = [for (final g in input['elements']) g['id']];
      final board = (ids.first as String).split('-').first;
      reviewedBoards.update(board, (n) => n + 1, ifAbsent: () => 1);
      expect(input['imagePanels'], {
        'left': 'style reference',
        'right': 'candidate',
      });
      expect(ByteData.sublistView(image).getUint32(16), 960);
      if (rejectedBoards.add(board)) {
        return {
          'approved': false,
          'reviewedGraphicIds': ids,
          'issues': [
            'Replace the crude subject with complete reference-style detail.',
          ],
          'referenceStyle': {
            ...referenceStyleApproval,
            'approved': false,
            'issues': [
              'Replace the crude subject with complete reference-style detail.',
            ],
          },
          'content': {'claims': [], 'noClaimGraphicIds': ids},
        };
      }
    }
    return super.generateVisual(
      instructions: instructions,
      prompt: prompt,
      schema: schema,
      model: model,
      image: image,
    );
  }
}

class _StyleCorrectionImages extends ProductionImages {
  _StyleCorrectionImages(super.output, this.corrected);
  final Uint8List corrected;
  @override
  Future<Uint8List> generate({
    required String model,
    required String prompt,
    required Uint8List reference,
    Uint8List? target,
  }) async {
    await super.generate(
      model: model,
      prompt: prompt,
      reference: reference,
      target: target,
    );
    return target == null ? output : corrected;
  }
}

class SourceDefectAi extends LinkedAi {
  bool rejected = false;
  @override
  Future<Map<String, dynamic>> generateVisual({
    required String instructions,
    required String prompt,
    required Map<String, dynamic> schema,
    required String model,
    required Uint8List image,
  }) async {
    if (!rejected &&
        (schema['properties'] as Map).containsKey('reviewedPartIds')) {
      rejected = true;
      final request = jsonDecode(prompt) as Map;
      return {
        'approved': false,
        'repairScope': 'source',
        'reviewedPartIds': [for (final p in request['parts']) p['id']],
        'issues': [
          'Baked connector occludes essential lettering in the source pixels.',
        ],
      };
    }
    return super.generateVisual(
      instructions: instructions,
      prompt: prompt,
      schema: schema,
      model: model,
      image: image,
    );
  }
}

// Synthetic pipeline regression, never an artwork-quality approval fixture.
class RoutingLayoutAi extends LinkedAi {
  RoutingLayoutAi(this.fixture);
  final Map fixture;
  int relationshipCalls = 0;
  @override
  Future<Map<String, dynamic>> generateVisual({
    required String instructions,
    required String prompt,
    required Map<String, dynamic> schema,
    required String model,
    required Uint8List image,
  }) async {
    final request = jsonDecode(prompt) as Map;
    if (request['units'] is List) {
      relationshipCalls++;
      final units = request['units'] as List;
      String id(String name) =>
          units.firstWhere((g) => g['name'] == name)['id'];
      return {
        'links': [
          for (final pair
              in units.length == 16
                  ? fixture['links'] as List
                  : [
                      {'from': units.first['name'], 'to': units.last['name']},
                    ])
            {
              'from': id(pair['from']),
              'to': id(pair['to']),
              'name': 'Dependency',
              'evidence': request['narration'],
              'stroke': '#167798',
              'via': [],
            },
        ],
      };
    }
    return super.generateVisual(
      instructions: instructions,
      prompt: prompt,
      schema: schema,
      model: model,
      image: image,
    );
  }
}

class RoutingLayoutImages extends _StyleCorrectionImages {
  RoutingLayoutImages(
    super.output,
    super.corrected,
    this.fixture, {
    required this.rejectReplacement,
  });
  final Map fixture;
  final bool rejectReplacement;
  @override
  Future<List<Map<String, dynamic>>> regions({
    required String model,
    required Uint8List image,
  }) async {
    if (rejectReplacement || base64Encode(image) == base64Encode(output)) {
      regionCalls++;
      final size = fixture['size'] as List;
      return [
        for (final unit in fixture['units'])
          {
            'name': unit['id'],
            'x': unit['bounds'][0] / size[0],
            'y': unit['bounds'][1] / size[1],
            'width': unit['bounds'][2] / size[0],
            'height': unit['bounds'][3] / size[1],
          },
      ];
    }
    return super.regions(model: model, image: image);
  }
}

Future<Uint8List> emptyRoutingSource(Color color) async {
  final recorder = PictureRecorder();
  Canvas(recorder)
      .drawRect(const Rect.fromLTWH(0, 0, 960, 540), Paint()..color = color);
  final picture = recorder.endRecording(),
      image = await picture.toImage(960, 540);
  try {
    return (await image.toByteData(format: ImageByteFormat.png))!.buffer
        .asUint8List();
  } finally {
    image.dispose();
    picture.dispose();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ArtworkStore art;
  late EditorCubit editor;
  late StudioCubit studio;
  late LinkedAi ai;
  late FakeSpeech speech;
  late Backup backups;
  late ProjectDirectorTools tools;
  late ProductionImages images;
  test('full narration selection removes empty 180-second gaps and tails, but preserves unselected content', () {
    final project = DoodleProject(
      scenes: [
        Scene(id: 'leading', holdDuration: 7),
        Scene(id: 'a', audioClips: [voice('a', 0, 2)]),
        Scene(id: 'old-gap', holdDuration: 180),
        Scene(id: 'b', audioClips: [voice('b', 0, 2)]),
        Scene(id: 'old-tail', holdDuration: 180),
        Scene(id: 'keep-camera', cameras: [CameraMove()]),
      ],
    );
    final all = DirectorAutomaticScope(project, {'a', 'b'});
    expect([all.first, all.last], [0, 4]);
    expect(all.removedEmptySceneIds, ['leading', 'old-gap', 'old-tail']);
    final subset = DirectorAutomaticScope(project, {'a'});
    expect([subset.first, subset.last], [1, 1]);
    expect(subset.removedEmptySceneIds, isEmpty);
    for (final gap in [
      Scene(id: 'old-gap', graphics: [Graphic(visible: false)]),
      Scene(id: 'old-gap', graphics: [Graphic(locked: true)]),
      Scene(id: 'old-gap', audioClips: [voice('muted', 0, 2, volume: 0)]),
    ]) {
      final protected = project.copyWith(
        scenes: [project.scenes[1], gap, project.scenes[3]],
      );
      expect(
        () => DirectorAutomaticScope(protected, {'a', 'b'}),
        throwsFormatException,
      );
    }
  });
  test('silent artwork and cameras inside the narration range are replaced, not empty; edges and subset boundaries stay intact', () {
    final project = DoodleProject(
      scenes: [
        Scene(
          id: 'before',
          graphics: [Graphic(text: 'Outside')],
        ),
        Scene(id: 'a', audioClips: [voice('a', 0, 2)]),
        Scene(
          id: 'drawing',
          graphics: [Graphic(text: 'Old diagram')],
        ),
        Scene(id: 'camera', cameras: [CameraMove()]),
        Scene(id: 'empty', holdDuration: 180),
        Scene(id: 'b', audioClips: [voice('b', 0, 2)]),
        Scene(
          id: 'after',
          graphics: [Graphic(text: 'Outside')],
        ),
      ],
    );
    final all = DirectorAutomaticScope(project, {'a', 'b'});
    expect([all.first, all.last], [1, 5]);
    expect(all.removedEmptySceneIds, ['empty']);
    expect(all.replacedSilentSceneIds, ['drawing', 'camera']);
    for (final id in ['a', 'b']) {
      final subset = DirectorAutomaticScope(project, {id});
      expect(subset.first, subset.last);
      expect(subset.removedEmptySceneIds, isEmpty);
      expect(subset.replacedSilentSceneIds, isEmpty);
    }
  });
  test('one bounded plan repair recovers overlong model text before image generation', () async {
    final invalid = story();
    invalid['scenes'][0]['focus'] = 'x' * (directorStoryShortTextLength + 1);
    ai.answers.addAll([invalid, story()]);
    final result = (await tools.execute(
      DirectorCommand('', 'direct_video', {'brief': ''}),
      tools.captureVersion(),
      () => true,
      (_) {},
    )).data;
    expect(result['ok'], true, reason: '$result');
    expect(ai.prompts.length, 2);
    expect(
      jsonDecode(ai.prompts.last)['previousPlanValidationError'],
      isNotEmpty,
    );
    expect(jsonDecode(ai.prompts.last)['previousPlan'], invalid);
    expect(images.calls, 2);
    final fields =
        directorStorySchema['properties']['scenes']['items']['properties'];
    expect(fields['focus']['maxLength'], directorStoryShortTextLength);
  });
  setUp(() async {
    art = ArtworkStore();
    editor = EditorCubit(
      art,
      project: DoodleProject(
        id: 'project',
        settings: const ProjectSettings(
          showBrand: false,
          transition: Transition.crossfade,
        ),
        music: const AudioClip(name: 'music.wav', data: 'bXVzaWM='),
        scenes: [
          Scene(
            id: 'selected',
            name: 'Old',
            holdDuration: 7,
            graphics: [Graphic(text: 'Old drawing', duration: 1)],
            cameras: [CameraMove(start: 0, end: 8)],
            audioClips: [
              voice('second', 5, 2, trim: 4, volume: .8),
              voice('first', 1, 2, trim: 1),
            ],
            sourceJson: {'Owner': 'original'},
          ),
          Scene(
            id: 'unselected',
            graphics: [Graphic(text: 'Keep', duration: 2)],
          ),
          Scene(
            id: 'last',
            graphics: [Graphic(text: 'Last', duration: 2)],
            audioClips: [voice('last', 0, 2)],
          ),
        ],
      ),
    );
    await editor.rebuild();
    ai = ResumableLinkedAi();
    speech = FakeSpeech();
    backups = Backup();
    studio = StudioCubit(
      repository: MemoryStudioRepository(),
      ai: ai,
      projectId: 'project:director',
      size: editor.state.project.settings.size,
      artworks: art,
    );
    images = ProductionImages(await png(const Color(0xffffffff)));
    tools = ProjectDirectorTools(
      editor: editor,
      studio: studio,
      speech: speech,
      waveforms: WaveformRepository(),
      save: () async => true,
      export: () async {},
      backups: backups,
      visualProduction: ReferenceProduction(
        planner: ai,
        images: images,
        vectorizer: FakeVectorizer(),
      ),
    );
    tools.setReferences([
      DirectorReference(
        DirectorImageRole.style,
        'Reference',
        await png(const Color(0xffffffff)),
      ),
    ]);
    await tools.projectAudio(() => true);
    await tools.attachProjectAudio({'selected'}, () => true);
  });
  tearDown(() async {
    await studio.close();
    await editor.close();
    await art.dispose();
  });

  Future<Map<String, dynamic>> direct({bool Function()? active}) async =>
      (await tools.execute(
        DirectorCommand('', 'direct_video', {'brief': 'Real connected lesson'}),
        tools.captureVersion(),
        active ?? () => true,
        (_) {},
      )).data;

  for (final sourceDefect in [false, true]) {
    test(
      'shared studio corrects rejected source/style before one audio-preserving commit: source=$sourceDefect',
      () async {
        final LinkedAi controlled = sourceDefect
            ? SourceDefectAi()
            : PerBoardStyleAi();
        final isolatedStudio = StudioCubit(
          repository: MemoryStudioRepository(),
          ai: controlled,
          projectId: 'style-test',
          size: editor.state.project.settings.size,
          artworks: art,
        );
        await isolatedStudio.load();
        addTearDown(isolatedStudio.close);
        final revised = ProductionImages(await png(const Color(0xfffefefe)));
        // Initial generation and revision must be distinct source pixels.
        final initial = images.output;
        final alternating = _StyleCorrectionImages(initial, revised.output);
        final runner = ProjectDirectorTools(
          editor: editor,
          studio: isolatedStudio,
          speech: speech,
          waveforms: WaveformRepository(),
          save: () async => true,
          export: () async {},
          backups: backups,
          visualProduction: ReferenceProduction(
            planner: controlled,
            images: alternating,
            vectorizer: FakeVectorizer(),
          ),
        );
        runner.setReferences([
          DirectorReference(DirectorImageRole.style, 'Reference', initial),
        ]);
        await runner.projectAudio(() => true);
        await runner.attachProjectAudio({'selected'}, () => true);
        controlled.answers.add(story());
        final original = editor.state.project;
        final result = (await runner.execute(
          DirectorCommand('', 'direct_video', {'brief': ''}),
          runner.captureVersion(),
          () => true,
          (_) {},
        )).data;
        expect(result['ok'], true, reason: '$result');
        if (controlled is PerBoardStyleAi) {
          expect(controlled.rejectedBoards.length, 2);
          expect(controlled.reviewedBoards.values, everyElement(2));
        }
        expect(alternating.calls, sourceDefect ? 3 : 4);
        expect(backups.original, same(original));
        final clips = editor.state.project.scenes
            .expand((s) => s.audioClips)
            .toList();
        expect(
          clips.where(
            (c) =>
                c.clip.data == original.scenes.first.audioClips.first.clip.data,
          ),
          isNotEmpty,
        );
        editor.undo();
        expect(editor.state.project, same(original));
      },
    );
  }

  for (final rejectReplacement in [false, true]) {
    test(
      'unroutable generated layout gets one isolated shared-studio correction; rejectAgain=$rejectReplacement',
      () async {
        final fixture = jsonDecode(
          await File(
            'test/fixtures/director_connections/dense_shared_dependency.json',
          ).readAsString(),
        ) as Map;
        final controlled = RoutingLayoutAi(fixture);
        final isolatedStudio = StudioCubit(
          repository: MemoryStudioRepository(),
          ai: controlled,
          projectId: 'routing-test',
          size: editor.state.project.settings.size,
          artworks: art,
        );
        await isolatedStudio.load();
        addTearDown(isolatedStudio.close);
        final initial = await emptyRoutingSource(const Color(0xffffffff));
        final revised = await emptyRoutingSource(const Color(0xfffefefe));
        final candidates = RoutingLayoutImages(
          initial,
          revised,
          fixture,
          rejectReplacement: rejectReplacement,
        );
        final runner = ProjectDirectorTools(
          editor: editor,
          studio: isolatedStudio,
          speech: speech,
          waveforms: WaveformRepository(),
          save: () async => true,
          export: () async {},
          backups: backups,
          visualProduction: ReferenceProduction(
            planner: controlled,
            images: candidates,
            vectorizer: FakeVectorizer(),
          ),
        );
        runner.setReferences([
          DirectorReference(DirectorImageRole.style, 'Reference', initial),
        ]);
        await runner.projectAudio(() => true);
        await runner.attachProjectAudio({'selected'}, () => true);
        controlled.answers.add(story());
        final original = editor.state.project;
        final result = (await runner.execute(
          DirectorCommand('', 'direct_video', {'brief': ''}),
          runner.captureVersion(),
          () => true,
          (_) {},
        )).data;
        expect(result['ok'], !rejectReplacement, reason: '$result');
        expect(backups.original, same(original));
        expect(candidates.calls, rejectReplacement ? 3 : 4);
        if (rejectReplacement) {
          expect(editor.state.project, same(original));
        } else {
          expect(
            editor.state.project.scenes
                .expand((s) => s.audioClips)
                .any(
                  (c) =>
                      c.clip.data ==
                      original.scenes.first.audioClips.first.clip.data,
                ),
            true,
          );
          editor.undo();
          expect(editor.state.project, same(original));
        }
      },
      // This exercises the real bounded dense-layout search in worker isolates.
      // Shared macOS runners take over 40 seconds; the default 30-second limit
      // tears down the editor before the result and causes a stale-project error.
      timeout: const Timeout(Duration(minutes: 2)),
    );
  }

  for (final rejectAgain in [false, true]) {
    test(
      'one region-only correction retains pixels, all review gates and durable retry bound: rejectAgain=$rejectAgain',
      () async {
        final original = editor.state.project, cache = PreparationMemory();
        await studio.close();
        final controlled = RegionReviewAi()..rejectAlways = rejectAgain;
        ai = controlled;
        studio = StudioCubit(
          repository: MemoryStudioRepository(),
          ai: ai,
          projectId: 'project:director',
          size: original.settings.size,
          artworks: art,
        );
        final revisionImages = RevisionImages(
          await png(const Color(0xff2874a6)),
        );
        images = revisionImages;
        revisionImages.beforeRevision = () async {
          expect(
            cache.saved!.separationRepairs['overview'],
            1,
            reason: 'Reserve repair before provider dispatch',
          );
          expect(cache.saved!.boards, isEmpty);
        };
        tools = ProjectDirectorTools(
          editor: editor,
          studio: studio,
          speech: speech,
          waveforms: WaveformRepository(),
          save: () async => true,
          export: () async {},
          backups: backups,
          preparations: cache,
          visualProduction: ReferenceProduction(
            planner: ai,
            images: images,
            vectorizer: ExactRevisionVectorizer(),
          ),
        );
        tools.setReferences([
          DirectorReference(
            DirectorImageRole.style,
            'Reference',
            await png(const Color(0xffffffff)),
          ),
        ]);
        await tools.projectAudio(() => true);
        await tools.attachProjectAudio({'selected'}, () => true);
        ai.answers.add(story());
        final result = await direct();
        expect(result['ok'], !rejectAgain, reason: '$result');
        expect(revisionImages.revisions, 1);
        expect(images.calls, 2);
        expect(images.regionCalls, 2);
        expect(revisionImages.issues!.single, contains('essential heading'));
        expect(cache.saved!.separationRepairs['overview'], 1);
        if (rejectAgain) {
          expect(identical(editor.state.project, original), true);
          final resumed = await direct();
          expect(resumed['ok'], false);
          expect(
            revisionImages.revisions,
            1,
            reason: 'Reopening/resuming cannot reset the correction bound',
          );
          expect(images.calls, 2);
          expect(images.regionCalls, 2);
        } else {
          expect(
            controlled.reviews,
            3,
            reason: 'Reject, revised-board review and untouched-board review',
          );
          expect(cache.saved!.boards, hasLength(2));
          expect(cache.saved!.pendingBoards, isEmpty);
          expect(
            cache.saved!.boards.firstWhere((b) => b.id == 'overview').image,
            base64Encode(revisionImages.output),
          );
          editor.undo();
          await settleEditor(editor);
          expect(identical(editor.state.project, original), true);
        }
      },
    );
  }

  test('revision-1 reviewed preparation actually reuses through automatic production without regeneration', () async {
    final original = editor.state.project;
    final cache = PreparationMemory();
    Future<void> reopen() async {
      tools = ProjectDirectorTools(
        editor: editor,
        studio: studio,
        speech: speech,
        waveforms: WaveformRepository(),
        save: () async => true,
        export: () async {},
        backups: backups,
        preparations: cache,
        visualProduction: ReferenceProduction(
          planner: ai,
          images: images,
          vectorizer: FakeVectorizer(),
        ),
      );
      tools.setReferences([
        DirectorReference(
          DirectorImageRole.style,
          'Reference',
          await png(const Color(0xffffffff)),
        ),
      ]);
      await tools.projectAudio(() => true);
      await tools.attachProjectAudio({'selected'}, () => true);
    }

    await reopen();
    ai.answers.add(story());
    (ai as ResumableLinkedAi).failSpeechLinks = true;
    expect((await direct())['ok'], false);
    final legacy = cache.saved!.toJson()..['revision'] = 1;
    legacy.remove('pendingBoards');
    legacy.remove('classifiedKinds');
    cache.saved = DirectorPreparation.fromJson(legacy);
    final before = images.calls, beforeRegions = images.regionCalls;
    (ai as ResumableLinkedAi).failSpeechLinks = false;
    editor.load(original);
    await settleEditor(editor);
    await reopen();
    final reused = await direct();
    expect(reused['ok'], true, reason: '$reused');
    expect(reused['reusedReviewedStoryboard'], true);
    expect(
      reused['reusedReviewedBoardIds'],
      containsAll(['overview', 'local']),
    );
    expect(images.calls, before);
    expect(images.regionCalls, beforeRegions);
  });

  test('guarded production retains exact v1 source as pending and repeats its reviews without regenerating images', () async {
    final original = editor.state.project, cache = PreparationMemory();
    DirectorSpendOperation? budget;
    Future<void> reopen() async {
      tools = ProjectDirectorTools(
        editor: editor,
        studio: studio,
        speech: speech,
        waveforms: WaveformRepository(),
        save: () async => true,
        export: () async {},
        backups: backups,
        preparations: cache,
        spending: budget,
        visualProduction: ReferenceProduction(
          planner: ai,
          images: images,
          vectorizer: FakeVectorizer(),
        ),
      );
      tools.setReferences([
        DirectorReference(
          DirectorImageRole.style,
          'Reference',
          await png(const Color(0xffffffff)),
        ),
      ]);
      await tools.projectAudio(() => true);
      await tools.attachProjectAudio({'selected'}, () => true);
    }

    await studio.load();
    await reopen();
    ai.answers.add(story());
    (ai as ResumableLinkedAi).failSpeechLinks = true;
    expect((await direct())['ok'], false);
    final legacy = cache.saved!.toJson()..['revision'] = 1;
    legacy.remove('pendingBoards');
    legacy.remove('classifiedKinds');
    legacy.remove('operationBinding');
    cache.saved = DirectorPreparation.fromJson(legacy);
    final oldImages = images.calls, oldRegions = images.regionCalls;
    final root = await Directory.systemTemp.createTemp(
      'guarded-legacy-preparation-',
    );
    budget = DirectorSpendOperation(
      FileDirectorSpendRepository(root),
      scopeId: 'project',
      limits: DirectorSpendLimits(text: 40),
    );
    try {
      budget.observeAccount({
        'type': 'chatgpt',
        'email': 'synthetic@example.invalid',
      });
      await budget.prepare(
        input: {'source': 'synthetic same source'},
        model: studio.state.model,
      );
      editor.load(original);
      await settleEditor(editor);
      await reopen();
      // If pending were wrongly promoted, this current separation rejection
      // would be bypassed. No old account-less approval is imported.
      ai.approveIndependentArtwork = false;
      final rejected = await direct();
      expect(rejected['ok'], false);
      expect(editor.state.project.toJson(), original.toJson());
      expect(images.calls, oldImages);
      expect(images.regionCalls, oldRegions);
      expect(cache.saved!.boards, isEmpty);
      expect(cache.saved!.pendingBoards, hasLength(2));
      expect(cache.saved!.operationBinding, budget.preparationBinding);
      final intact = cache.saved!;
      cache.saved = DirectorPreparation.fromJson({
        ...intact.toJson(),
        'input': 'f' * 64,
      });
      final mismatch = await direct();
      expect(mismatch['ok'], false);
      expect(mismatch.toString(), contains(directorPreparationChanged));
      expect(
        cache.saved!.input,
        'f' * 64,
        reason: 'A same-bound mismatch cannot overwrite pending source',
      );
      expect(images.calls, oldImages);
      expect(images.regionCalls, oldRegions);
      cache.saved = intact;
      ai.approveIndependentArtwork = true;
      (ai as ResumableLinkedAi).failSpeechLinks = false;
      final resumed = await direct();
      expect(resumed['ok'], true, reason: '$resumed');
      expect(
        resumed['reusedPendingBoardIds'],
        containsAll(['overview', 'local']),
      );
      expect(images.calls, oldImages);
      expect(images.regionCalls, oldRegions);
    } finally {
      await budget.close();
      await root.delete(recursive: true);
    }
  });

  test('a new director session reuses only matching reviewed source/regions, and still synchronizes/commits once', () async {
    final original = editor.state.project;
    final cache = PreparationMemory();
    Future<void> reopen({Color style = const Color(0xffffffff)}) async {
      tools = ProjectDirectorTools(
        editor: editor,
        studio: studio,
        speech: speech,
        waveforms: WaveformRepository(),
        save: () async => true,
        export: () async {},
        backups: backups,
        preparations: cache,
        visualProduction: ReferenceProduction(
          planner: ai,
          images: images,
          vectorizer: FakeVectorizer(),
        ),
      );
      tools.setReferences([
        DirectorReference(
          DirectorImageRole.style,
          'Reference',
          await png(style),
        ),
      ]);
      await tools.projectAudio(() => true);
      await tools.attachProjectAudio({'selected'}, () => true);
    }

    await reopen();
    ai.answers.add(story());
    (ai as ResumableLinkedAi).failSpeechLinks = true;
    final first = await direct();
    expect(first['ok'], false);
    expect(editor.state.project.toJson(), original.toJson());
    expect(cache.saved!.boards, hasLength(2));
    (ai as ResumableLinkedAi).failSpeechLinks = false;
    final imageCalls = images.calls, regionCalls = images.regionCalls;
    final approved = cache.saved!.toJson();
    final validPreparation = cache.saved!;
    // Even internally consistent cached checksums cannot waive the real pixel
    // guard: a source with coloured ink and erased vectors must be rejected.
    final damaged = validPreparation.boards.first.copyWith(
      image: base64Encode(await png(const Color(0xff2874a6))),
      parts: [
        for (final p in validPreparation.boards.first.parts)
          p
              .proposeSvg(
                '<svg xmlns="http://www.w3.org/2000/svg" width="8" height="8"><rect width="8" height="8" fill="white"/></svg>',
              )
              .acceptSvg(),
      ],
    );
    cache.saved = validPreparation.reviewed(damaged);
    editor.load(original);
    await settleEditor(editor);
    await reopen();
    final rejected = await direct();
    expect(rejected['ok'], false);
    expect(editor.state.project.toJson(), original.toJson());
    expect(images.calls, imageCalls);
    cache.saved = validPreparation;
    editor.load(original);
    await settleEditor(editor);
    await reopen();
    // A source/region checkpoint cannot waive current factual-content review.
    // This fake approval deliberately contradicts its unsupported claim ledger.
    ai.unsupportedContentClaim =
        'A private package is published in a registry.';
    final ungrounded = await direct();
    expect(ungrounded['ok'], false);
    expect(editor.state.project.toJson(), original.toJson());
    expect(images.calls, imageCalls);
    expect(images.regionCalls, regionCalls);
    expect(cache.saved!.toJson(), approved);
    ai.unsupportedContentClaim = null;
    await reopen();
    // No new story answer or artwork is supplied. A cache miss must fail.
    final resumed = await direct();
    expect(resumed['ok'], true, reason: '$resumed');
    expect(resumed['reusedReviewedStoryboard'], true);
    expect(
      resumed['reusedReviewedBoardIds'],
      containsAll(['overview', 'local']),
    );
    expect(images.calls, imageCalls);
    expect(images.regionCalls, regionCalls);
    expect(cache.saved!.toJson(), approved);
    editor.undo();
    expect(editor.state.project.toJson(), original.toJson());
    // A genuine explicit content rejection allows one isolated candidate, not
    // replacement of the entire plan or silent acceptance of rejected pixels.
    await reopen();
    final otherBoard = cache.saved!.boards.last.toJson();
    (ai as ResumableLinkedAi).explicitReviewRejections = 1;
    final noOp = await direct();
    expect(noOp['ok'], false);
    expect(cache.saved!.toJson(), approved);
    expect(editor.state.project.toJson(), original.toJson());
    expect(images.calls, imageCalls + 1);
    images.replacementOutput = await png(const Color(0xfffefefe));
    await reopen();
    (ai as ResumableLinkedAi).explicitReviewRejections = 2;
    final repeated = await direct();
    expect(repeated['ok'], false);
    expect(editor.state.project.toJson(), original.toJson());
    expect(images.calls, imageCalls + 2);
    expect(cache.saved!.toJson(), approved);
    expect(cache.saved!.boards.last.toJson(), otherBoard);
    // A late candidate after cancellation cannot overwrite the saved source,
    // other board, audio, story or the original document.
    await reopen();
    (ai as ResumableLinkedAi).explicitReviewRejections = 1;
    images.pending = Completer<Uint8List>();
    images.generationStarted = Completer<void>();
    var operationActive = true;
    final late = direct(active: () => operationActive);
    await images.generationStarted!.future;
    operationActive = false;
    images.pending!.complete(images.replacementOutput!);
    expect((await late)['ok'], false);
    expect(cache.saved!.toJson(), approved);
    expect(editor.state.project.toJson(), original.toJson());
    images.pending = null;
    images.generationStarted = null;
    // Cache storage remains best effort, with an explicit failure note. A
    // validated document may commit, but cannot claim its correction was saved.
    await reopen();
    (ai as ResumableLinkedAi).explicitReviewRejections = 1;
    cache.failWrites = true;
    final unsavedCorrection = await direct();
    cache.failWrites = false;
    expect(unsavedCorrection['ok'], true);
    expect(
      (unsavedCorrection['synchronizationNotes'] as List).whereType<Map>().any(
        (note) => note['reviewedPreparationSaved'] == false,
      ),
      true,
    );
    expect(cache.saved!.toJson(), approved);
    editor.undo();
    expect(editor.state.project.toJson(), original.toJson());
    await reopen();
    (ai as ResumableLinkedAi).explicitReviewRejections = 1;
    final corrected = await direct();
    expect(corrected['ok'], true, reason: '$corrected');
    expect(
      images.prompt,
      contains('never attached across a folder or panel border'),
    );
    expect(images.prompt, contains('Leave a visible empty gap'));
    expect(images.calls, imageCalls + 5);
    expect(
      cache.saved!.boards.singleWhere((b) => b.id == 'local').toJson(),
      otherBoard,
    );
    expect(cache.saved!.story, validPreparation.story);
    expect(cache.saved!.input, validPreparation.input);
    expect(cache.saved!.reference, validPreparation.reference);
    expect(corrected['reusedReviewedBoardIds'], ['local']);
    editor.undo();
    expect(editor.state.project.toJson(), original.toJson());
    editor.load(original);
    await settleEditor(editor);
    await reopen(style: const Color(0xff008080));
    ai.answers.add(story());
    final different = await direct();
    expect(different['ok'], true, reason: '$different');
    expect(different['reusedReviewedStoryboard'], false);
    expect(images.calls, imageCalls + 7);
  });

  test('native example qualification preserves source preparation, audio, returns and one-step history', () async {
    final original = editor.state.project.copyWith(
      settings: editor.state.project.settings.copyWith(aspect: 2),
    );
    editor.load(original);
    await settleEditor(editor);
    final cache = PreparationMemory();
    Future<void> reopen() async {
      tools = ProjectDirectorTools(
        editor: editor,
        studio: studio,
        speech: speech,
        waveforms: WaveformRepository(),
        save: () async => true,
        export: () async {},
        backups: backups,
        preparations: cache,
        visualProduction: ReferenceProduction(
          planner: ai,
          images: images,
          vectorizer: FakeVectorizer(),
        ),
      );
      tools.setReferences([
        DirectorReference(
          DirectorImageRole.style,
          'Reference',
          await png(const Color(0xffffffff)),
        ),
      ]);
      await tools.projectAudio(() => true);
      await tools.attachProjectAudio({'selected'}, () => true);
    }

    final controlled = ai as ResumableLinkedAi;
    await reopen();
    ai.answers.add(story());
    controlled.failSpeechLinks = true;
    expect((await direct())['ok'], false);
    final approved = cache.saved!.toJson();
    final calls = images.calls, regions = images.regionCalls;
    controlled.failSpeechLinks = false;
    controlled.qualifyStructure = true;
    controlled.malformedQualificationLedger = true;
    await reopen();
    expect((await direct())['ok'], false);
    expect(cache.saved!.toJson(), approved);
    expect(editor.state.project.toJson(), original.toJson());
    expect(images.calls, calls);
    controlled.malformedQualificationLedger = false;
    await reopen();
    final result = await direct();
    expect(result['ok'], true, reason: '$result');
    expect(images.calls, calls);
    expect(images.regionCalls, regions);
    expect(cache.saved!.toJson(), approved);
    final qualified = editor.state.project.scenes
        .where((s) => s.graphics.any(isDirectorExampleQualification))
        .toList();
    expect(
      qualified,
      hasLength(2),
      reason: 'Original and return visits retain the qualifier.',
    );
    for (final scene in qualified) {
      await verifyDirectorExampleQualificationTiming(
        scene: scene,
        settings: original.settings,
        art: art,
        active: () => true,
      );
    }
    final produced = editor.state.project.encode();
    expect(DoodleProject.decode(produced).encode(), produced);
    editor.undo();
    expect(editor.state.project.toJson(), original.toJson());
    editor.redo();
    await settleEditor(editor);
    expect(editor.state.project.encode(), produced);
  });

  test('unsafe generated separation rejects atomically after backup, without changing original audio or accepting a flattened board', () async {
    final original = editor.state.project;
    final json = original.encode();
    ai.answers.add(story());
    ai.approveIndependentArtwork = false;
    final result = await direct();
    expect(result['ok'], false);
    expect(result['reason'], contains(directorSeparationRejected));
    expect(backups.original, same(original));
    expect(editor.state.project.encode(), json);
    expect(images.prompt, contains(directorIndependentArtworkDirection));
  });

  test('automatic reflow compacts gaps, reuses boards, preserves audio and commits once', () async {
    final original = editor.state.project;
    ai.answers.add(story());
    final result = await direct();
    expect(result['ok'], true, reason: '$result');
    expect(backups.original, same(original));
    expect(result['recordingDuration'], 4);
    expect(
      images.calls,
      2,
      reason: 'Overview return must reuse the original board',
    );
    expect(speech.analyses, 2, reason: 'Prepared clip transcripts are reused');
    final generated = editor.state.project.scenes.take(3).toList();
    expect(generated.map((s) => s.name), [
      'الخريطة الرئيسية',
      'Path',
      'الخريطة الرئيسية',
    ]);
    expect(generated.last.graphics.every((g) => g.duration == 0), isTrue);
    // Attention review is part of direct_video before its one history commit;
    // it does not require a follow-up prompt or a separate camera transaction.
    expect(
      generated.every(
        (s) => s.sourceJson['FlutterDirectorAttentionReview'] is Map,
      ),
      true,
    );
    expect(
      (result['synchronizationNotes'] as List)
          .where((n) => n['attentionReview'] is Map)
          .length,
      generated.length,
    );
    expect(
      generated.first.graphics.first.svg,
      generated.last.graphics.first.svg,
    );
    expect(
      generated.first.graphics.first.sourceJson['FlutterReferenceSource'],
      generated.last.graphics.first.sourceJson['FlutterReferenceSource'],
    );
    expect(
      generated.first.graphics.first.id,
      isNot(generated.last.graphics.first.id),
    );
    expect(
      generated.expand((s) => s.graphics).map((g) => g.id).toSet().length,
      generated.fold<int>(0, (n, s) => n + s.graphics.length),
    );
    expect(editor.state.project.scenes[3], same(original.scenes[1]));
    expect(editor.state.project.scenes[4], same(original.scenes[2]));
    expect(editor.state.project.music, same(original.music));
    final plan = await ProjectPlan.build(editor.state.project, art);
    final narration = resolveAudioRegions(plan)
        .where((r) => !r.loop)
        .take(4)
        .toList();
    expect(narration.map((r) => r.mixGroup).toSet().length, 1);
    expect(
      generated.map((s) => s.sourceJson[sceneNarrationGroupKey]).toSet().length,
      1,
    );
    expect(plan.segments.take(3).map((s) => s.plan.duration), [1, 2, 1]);
    expect(plan.segments[2].end, 4);
    final clips = generated.expand((s) => s.audioClips).toList();
    expect(clips.map((c) => c.clip.name), [
      'first.m4a',
      'first.m4a',
      'second.m4a',
      'second.m4a',
    ]);
    expect(clips.map((c) => [c.clip.trimStart, c.clip.trimEnd]), [
      [1, 2],
      [2, 3],
      [4, 5],
      [5, 6],
    ]);
    expect(clips.map((c) => c.clip.volume), [.7, .7, .8, .8]);
    expect(clips.every((c) => c.clip.beforeLeveling != null), isTrue);
    expect(generated.first.sourceJson[directorStoryKey]['originalWords'], [
      'term 0',
    ]);
    expect(
      generated.first.sourceJson[directorStoryKey]['corrections'],
      story()['corrections'],
    );
    final encoded = editor.state.project.encode();
    expect(DoodleProject.decode(encoded).encode(), encoded);
    editor.undo();
    await settleEditor(editor);
    expect(editor.state.project, same(original));
    editor.redo();
    await settleEditor(editor);
    expect(editor.state.project.encode(), encoded);
  });

  test('disk failure stops before planning or changing the document', () async {
    final original = editor.state.project;
    backups.fail = true;
    expect((await direct())['ok'], false);
    expect(editor.state.project, same(original));
    expect(ai.prompts, isEmpty);
    expect(images.calls, 0);
  });

  test('automatic host removes obsolete empty holds and restores them with one Undo', () async {
    final source = editor.state.project;
    editor.change(
      source.copyWith(
        scenes: [
          source.scenes.first,
          Scene(id: 'old-gap', holdDuration: 180),
          source.scenes.firstWhere((s) => s.id == 'last'),
          Scene(id: 'old-tail', holdDuration: 180),
        ],
      ),
    );
    await settleEditor(editor);
    final original = editor.state.project;
    await tools.projectAudio(() => true);
    await tools.attachProjectAudio({'selected', 'last'}, () => true);
    final plan = story();
    plan['boards'] = [plan['boards'][0]];
    plan['scenes'] = [
      {
        'board': 'overview',
        'focus': 'Complete lesson',
        'firstWord': 0,
        'lastWord': 5,
      },
    ];
    ai.answers.add(plan);
    final result = await direct();
    expect(result['ok'], true, reason: '$result');
    expect(result['recordingDuration'], 6);
    expect(
      result['removedEmptySceneIds'],
      containsAll(['old-gap', 'old-tail']),
    );
    expect(
      editor.state.project.scenes.every((s) => s.holdDuration < 180),
      isTrue,
    );
    expect(editor.state.project.scenes.first.audioClips.map((c) => c.start), [
      0,
      2,
      4,
    ]);
    editor.undo();
    await settleEditor(editor);
    expect(editor.state.project, same(original));
  });

  test(
    'automatic reflow reads the full source trim beyond obsolete scene bounds',
    () async {
      final original = editor.state.project;
      editor.change(
        original.copyWith(
          scenes: [
            original.scenes.first.copyWith(
              holdDuration: 0,
              audioClips: [
                voice('first', 1, 2, trim: 1),
                voice('second', 7, 2, trim: 4),
              ],
            ),
            ...original.scenes.skip(1),
          ],
        ),
      );
      await settleEditor(editor);
      await tools.projectAudio(() => true);
      final attached = await tools.attachProjectAudio({'selected'}, () => true);
      expect(attached.single.source.clips.last.duration, 1);
      final analyses = speech.analyses;
      ai.answers.add(story());
      final result = await direct();
      expect(result['ok'], true, reason: '$result');
      expect(result['recordingDuration'], 4);
      expect(speech.analyses, analyses + 1);
      expect(editor.state.project.scenes[2].audioClips.last.clip.trimEnd, 6);
    },
  );

  test(
    'cancellation during backup rejects the result without consuming inference',
    () async {
      final original = editor.state.project;
      backups.gate = Completer<void>();
      var active = true;
      final pending = direct(active: () => active);
      await Future<void>.delayed(Duration.zero);
      active = false;
      backups.gate!.complete();
      expect((await pending)['ok'], false);
      expect(editor.state.project, same(original));
      expect(ai.prompts, isEmpty);
    },
  );

  test('automatic reflow replaces silent old artwork and cameras between recordings, preserves outside content and restores all with one Undo', () async {
    final source = editor.state.project;
    final before = Scene(
      id: 'before',
      graphics: [Graphic(text: 'Keep before')],
    );
    final after = Scene(
      id: 'after',
      graphics: [Graphic(text: 'Keep after')],
    );
    editor.change(
      source.copyWith(
        scenes: [
          before,
          source.scenes.first,
          source.scenes[1].copyWith(
            cameras: [CameraMove()],
            sourceJson: {'Owner': 'silent original'},
          ),
          Scene(id: 'camera', cameras: [CameraMove()]),
          source.scenes.last,
          after,
        ],
      ),
    );
    await settleEditor(editor);
    final original = editor.state.project;
    final originalEncoding = original.encode();
    await tools.projectAudio(() => true);
    await tools.attachProjectAudio({'last', 'selected'}, () => true);
    final plan = story();
    plan['boards'] = [plan['boards'][0]];
    plan['scenes'] = [
      {
        'board': 'overview',
        'focus': 'Complete lesson',
        'firstWord': 0,
        'lastWord': 5,
      },
    ];
    ai.answers.add(plan);
    final result = await direct();
    expect(result['ok'], true, reason: '$result');
    expect(backups.original, same(original));
    expect(backups.original!.encode(), originalEncoding);
    expect(result['replacedSilentSceneIds'], ['unselected', 'camera']);
    expect(result['removedEmptySceneIds'], isEmpty);
    expect(result['recordingDuration'], 6);
    final next = editor.state.project;
    expect(next.scenes.length, 3);
    expect(next.scenes.first, same(before));
    expect(next.scenes.last, same(after));
    expect(next.settings, same(original.settings));
    expect(next.music, same(original.music));
    expect(next.id, original.id);
    final directed = next.scenes[1];
    expect(directed.cameras, isEmpty);
    expect(directed.audioClips.map((c) => c.clip.name), [
      'first.m4a',
      'second.m4a',
      'last.m4a',
    ]);
    expect(directed.audioClips.map((c) => c.start), [0, 2, 4]);
    final originals = [
      original.scenes[1].audioClips[1],
      original.scenes[1].audioClips[0],
      original.scenes[4].audioClips.single,
    ];
    for (var i = 0; i < originals.length; i++) {
      expect(directed.audioClips[i].clip.toJson(), originals[i].clip.toJson());
    }
    final encoded = next.encode();
    expect(DoodleProject.decode(encoded).encode(), encoded);
    editor.undo();
    await settleEditor(editor);
    expect(editor.state.project, same(original));
    expect(editor.state.project.encode(), originalEncoding);
    editor.redo();
    await settleEditor(editor);
    expect(editor.state.project.encode(), encoded);
  });

  for (final (label, gap) in [
    ('audible', Scene(id: 'gap', audioClips: [voice('unselected', 0, 2)])),
    ('muted', Scene(id: 'gap', audioClips: [voice('muted', 0, 2, volume: 0)])),
    ('locked', Scene(id: 'gap', graphics: [Graphic(locked: true)])),
    ('hidden', Scene(id: 'gap', graphics: [Graphic(visible: false)])),
  ]) {
    test(
      'automatic reflow rejects intervening protected content $label',
      () async {
        final source = editor.state.project;
        editor.change(
          source.copyWith(
            scenes: [source.scenes.first, gap, source.scenes.last],
          ),
        );
        await settleEditor(editor);
        final original = editor.state.project;
        await tools.projectAudio(() => true);
        await tools.attachProjectAudio({'selected', 'last'}, () => true);
        expect((await direct())['ok'], false);
        expect(editor.state.project, same(original));
        expect(backups.original, isNull);
        expect(ai.prompts, isEmpty);
        expect(images.calls, 0);
      },
    );
  }

  test('protected drawings reject before backup, and stale audio rejects before inference', () async {
    final source = editor.state.project;
    editor.change(
      source.copyWith(
        scenes: [
          source.scenes.first.copyWith(
            graphics: [
              source.scenes.first.graphics.first.copyWith(locked: true),
            ],
          ),
          ...source.scenes.skip(1),
        ],
      ),
    );
    await settleEditor(editor);
    expect((await direct())['ok'], false);
    await tools.projectAudio(() => true);
    await tools.attachProjectAudio({'selected'}, () => true);
    expect((await direct())['ok'], false);
    expect(backups.original, isNull);
    expect(ai.prompts, isEmpty);
  });

  test(
    'invalid word coverage fails atomically before image generation',
    () async {
      final source = editor.state.project;
      final invalid = story();
      invalid['scenes'][1]['firstWord'] = 0;
      ai.answers.addAll([invalid, invalid]);
      expect((await direct())['ok'], false);
      expect(editor.state.project, same(source));
      expect(images.calls, 0);
      expect(tools.context()['automaticOriginalBackup'], '/original.mbsketch');
      expect(ai.prompts.length, directorStoryPlanAttempts);
    },
  );

  test(
    'late image output cannot overwrite intervening document edits',
    () async {
      final source = editor.state.project;
      ai.answers.add(story());
      images.pending = Completer();
      final pending = direct();
      while (ai.prompts.isEmpty) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      await Future<void>.delayed(const Duration(milliseconds: 10));
      final changed = source.copyWith(title: 'Manual edit');
      editor.change(changed);
      images.pending!.complete(await png(const Color(0xffffffff)));
      expect((await pending)['ok'], false);
      expect(editor.state.project, same(changed));
    },
  );

  test(
    'backup store saves distinct verified Arabic originals without overwriting',
    () async {
      final dir = await Directory.systemTemp.createTemp('director-original-');
      try {
        final store = FileDirectorBackupStore(dir);
        final original = editor.state.project.copyWith(title: 'الأصل');
        final a = await store.write(original), b = await store.write(original);
        expect(a, isNot(b));
        expect(await File(a).readAsString(), original.encode());
        expect(await File(b).readAsString(), original.encode());
        expect((await dir.list().toList()).length, 2);
      } finally {
        await dir.delete(recursive: true);
      }
    },
  );

  test(
    'early planning receives real native capabilities only when available',
    () async {
      final track = DirectorNarrationTrack(
        await tools.attachProjectAudio({'selected'}, () => true),
      );
      ai.answers.addAll([story(), story()]);
      final planner = DirectorStoryPlanner(ai);
      await planner.plan(
        track,
        model: 'test',
        effort: '',
        direction: 'Explain the recording',
        active: () => true,
      );
      expect(
        jsonDecode(ai.prompts.last).containsKey('nativeTechnicalCapabilities'),
        false,
      );
      expect(
        ai.instructionHistory.last,
        isNot(contains(technicalTeachingCapabilities)),
      );
      await planner.plan(
        track,
        model: 'test',
        effort: '',
        direction: 'Explain the recording',
        active: () => true,
        nativeCapabilities: technicalTeachingCapabilities,
      );
      expect(jsonDecode(ai.prompts.last)['nativeTechnicalCapabilities'], true);
      expect(
        ai.instructionHistory.last,
        contains(technicalTeachingCapabilities),
      );
      expect(ai.instructionHistory.last, contains('require its image backend'));
    },
  );

  test(
    'story word validation rejects lost ranges and invalid corrections',
    () async {
      final selected = await tools.attachProjectAudio({'selected'}, () => true);
      final track = DirectorNarrationTrack(selected);
      final valid = DirectorStoryPlan(story(), track);
      expect(valid.correctedWords.first.text, 'Path');
      expect(track.words.first.text, 'term 0');
      expect(valid.audio.fold<double>(0, (n, a) => n + a.duration), 4);
      for (final change in [
        (Map<String, dynamic> j) => j['scenes'].removeLast(),
        (Map<String, dynamic> j) => j['scenes'][0]['board'] = 'missing',
        (Map<String, dynamic> j) => j['corrections'][0]['text'] = 'two tokens',
        (Map<String, dynamic> j) => j['corrections'][0]['word'] = 99,
        (Map<String, dynamic> j) =>
            j['boards'].add(<String, dynamic>{...j['boards'][0]}),
      ]) {
        final invalid = jsonDecode(jsonEncode(story())) as Map<String, dynamic>;
        change(invalid);
        expect(() => DirectorStoryPlan(invalid, track), throwsFormatException);
      }
    },
  );

  test('semantic plan failures identify the rejected condition without weakening narration coverage', () async {
    final track = DirectorNarrationTrack(
      await tools.attachProjectAudio({'selected'}, () => true),
    );
    final cases = <String, void Function(Map<String, dynamic>)>{
      'missing_boards': (j) => j['boards'].clear(),
      'duplicate_board_key': (j) =>
          j['boards'].add(<String, dynamic>{...j['boards'][0]}),
      'unknown_board': (j) => j['scenes'][2]['board'] = 'unknown',
      'unused_board': (j) => j['boards'].add(<String, dynamic>{
        ...j['boards'][1],
        'key': 'unused',
      }),
      'invalid_board_role': (j) => j['boards'][1]['role'] = 'cover',
      'multiple_overviews': (j) => j['boards'][1]['role'] = 'overview',
      'missing_overview': (j) => j['boards'][0]['role'] = 'detail',
      'overview_must_start': (j) {
        j['boards'].add(<String, dynamic>{...j['boards'][1], 'key': 'other'});
        j['scenes'][0]['board'] = 'local';
        j['scenes'][1]['board'] = 'overview';
        j['scenes'][2]['board'] = 'other';
      },
      'missing_overview_return': (j) {
        j['boards'].add(<String, dynamic>{...j['boards'][1], 'key': 'other'});
        j['scenes'][2]['board'] = 'other';
      },
    };
    for (final entry in cases.entries) {
      final invalid = story();
      entry.value(invalid);
      expect(
        () => DirectorStoryPlan(invalid, track),
        throwsA(
          isA<DirectorStoryPlanFailure>().having(
            (e) => e.diagnostic['code'],
            'validation code',
            entry.key,
          ),
        ),
      );
    }
  });

  test('real long-lesson plan allows several boards for one topic and still requires overview returns between different topics', () {
    final fixture = jsonDecode(
      File('test/fixtures/video_director_storyboard/multi_board_topics.json')
          .readAsStringSync(),
    ) as Map<String, dynamic>;
    final count = fixture['wordCount'] as int;
    final duration = fixture['duration'] as double;
    final clip = SceneAudioClip(
      id: 'complete-lesson',
      start: 0,
      sourceDuration: duration,
      clip: voice('complete-lesson', 0, duration).clip,
    );
    final track = DirectorNarrationTrack([
      DirectorProjectNarration(
        DirectorProjectAudioScene(
          scene: Scene(),
          start: 0,
          duration: duration,
          clips: [clip],
        ),
        [
          SpeechTranscript(
            engine: 'fixture',
            fingerprint: 'complete-lesson',
            words: [
              for (var i = 0; i < count; i++)
                SpeechWord(
                  'word$i',
                  i * duration / count,
                  (i + 1) * duration / count,
                  1,
                ),
            ],
          ),
        ],
      ),
    ]);
    final json = fixture['plan'] as Map<String, dynamic>;
    expect(
      () => DirectorStoryPlan(json, track),
      throwsA(
        isA<DirectorStoryPlanFailure>().having(
          (e) => e.diagnostic['code'],
          'legacy rejection',
          'missing_overview_return',
        ),
      ),
    );
    for (final board in json['boards'] as List) {
      board['topic'] = fixture['topics'][board['key']];
    }
    final plan = DirectorStoryPlan(json, track);
    expect(plan.boards, hasLength(8));
    expect(plan.scenes, hasLength(15));
    expect(
      plan.audio.fold<int>(0, (n, a) => n + a.transcript.words.length),
      count,
    );
    expect(
      plan.audio.fold<double>(0, (n, a) => n + a.duration),
      closeTo(duration, 1e-6),
    );
    expect(
      plan.audio
          .expand((a) => a.clips)
          .every(
            (c) =>
                c.clip.data == clip.clip.data &&
                c.clip.volume == clip.clip.volume,
          ),
      true,
    );
    final audio = plan.audio.expand((a) => a.clips).toList();
    expect(audio.first.clip.trimStart, 0);
    expect(audio.last.clip.trimEnd, closeTo(duration, 1e-6));
    for (var i = 1; i < audio.length; i++) {
      expect(audio[i].clip.trimStart, closeTo(audio[i - 1].clip.trimEnd, 1e-6));
    }
    final missingReturn = jsonDecode(jsonEncode(json)) as Map<String, dynamic>;
    // Remove the overview visit before Path while retaining every spoken word.
    missingReturn['scenes'][6]['board'] = 'git_dependency';
    expect(
      () => DirectorStoryPlan(missingReturn, track),
      throwsA(
        isA<DirectorStoryPlanFailure>().having(
          (e) => e.diagnostic['code'],
          'topic boundary rejection',
          'missing_overview_return',
        ),
      ),
    );
  });

  test('repair receives the exact rejected plan and missing overview return, then commits once', () async {
    final original = editor.state.project;
    final invalid = story();
    invalid['boards'].add(<String, dynamic>{
      ...invalid['boards'][1],
      'key': 'other',
    });
    invalid['scenes'][2]['board'] = 'other';
    ai.answers.addAll([invalid, story()]);
    final result = await direct();
    expect(result['ok'], true, reason: '$result');
    expect(ai.prompts, hasLength(directorStoryPlanAttempts));
    final repair = jsonDecode(ai.prompts.last) as Map;
    expect(repair['previousPlan'], invalid);
    expect(repair['previousPlanValidation'], {
      'code': 'missing_overview_return',
      'scene': 2,
      'previousDetail': 'local',
      'nextDetail': 'other',
      'overview': 'overview',
    });
    expect(images.calls, 2);
    editor.undo();
    await settleEditor(editor);
    expect(editor.state.project, same(original));
  });

  test('multi-recording storyboard preserves leading/trailing silence without empty per-clip transcripts', () {
    const durations = [4.5, 5.0, 3.25];
    const placements = [0.0, 7.25, 200.3];
    const starts = [
      [.3, 1.8],
      [.7, 2.8],
      [.2, 1.6],
    ];
    const ends = [
      [1.4, 4.1],
      [2.0, 4.5],
      [1.2, 2.9],
    ];
    final originals = [
      for (var i = 0; i < durations.length; i++)
        voice('source-$i', placements[i], durations[i], trim: 1.2),
    ];
    final track = DirectorNarrationTrack([
      for (var i = 0; i < originals.length; i++)
        DirectorProjectNarration(
          DirectorProjectAudioScene(
            scene: Scene(),
            start: 0,
            duration: placements[i] + durations[i],
            clips: [originals[i]],
          ),
          [
            SpeechTranscript(
              engine: 'fixture',
              fingerprint: 'source-$i',
              words: [
                for (var w = 0; w < 2; w++)
                  SpeechWord(
                    'كلمة${i * 2 + w}',
                    placements[i] + starts[i][w],
                    placements[i] + ends[i][w],
                    1,
                  ),
              ],
            ),
          ],
        ),
    ]);
    final json = story();
    json['corrections'] = [];
    json['scenes'][0]['lastWord'] = 1;
    json['scenes'][1]['firstWord'] = 2;
    json['scenes'][1]['lastWord'] = 3;
    json['scenes'][2]['firstWord'] = 4;
    json['scenes'][2]['lastWord'] = 5;
    final plan = DirectorStoryPlan(json, track);
    expect(plan.audio.map((a) => a.duration), durations);
    expect(plan.audio.map((a) => a.transcript.words.first.start), [
      closeTo(.3, 1e-9),
      closeTo(.7, 1e-9),
      closeTo(.2, 1e-9),
    ]);
    for (var i = 0; i < originals.length; i++) {
      final slice = plan.audio[i];
      expect(slice.clips, hasLength(1));
      expect(slice.byClip.values.single.words, hasLength(2));
      expect(slice.clips.single.clip.toJson(), originals[i].clip.toJson());
    }
    // Also cut inside a recording, retaining the silence across source joins.
    json['scenes'][0]['lastWord'] = 2;
    json['scenes'][1]['firstWord'] = 3;
    json['scenes'][1]['lastWord'] = 4;
    json['scenes'][2]['firstWord'] = 5;
    final split = DirectorStoryPlan(json, track);
    expect(
      split.audio.fold<int>(0, (n, a) => n + a.transcript.words.length),
      6,
    );
    expect(
      split.audio.fold<double>(0, (n, a) => n + a.duration),
      closeTo(track.duration, 1e-9),
    );
    expect(
      split.audio.every(
        (a) => a.clips.every((c) => a.byClip[c.id]!.words.isNotEmpty),
      ),
      true,
    );
  });

  test('a repeated semantic failure reports the specific cause without images or partial edits', () async {
    final original = editor.state.project;
    final invalid = story();
    invalid['boards'].add(<String, dynamic>{
      ...invalid['boards'][1],
      'key': 'other',
    });
    invalid['scenes'][2]['board'] = 'other';
    ai.answers.addAll([invalid, invalid]);
    final result = await direct();
    expect(result['ok'], false);
    expect(
      (result['planningValidation'] as Map)['code'],
      'missing_overview_return',
    );
    expect(result['reason'], contains('shared overview'));
    expect(editor.state.project, same(original));
    expect(ai.prompts, hasLength(directorStoryPlanAttempts));
    expect(images.calls, 0);
    expect(backups.original, same(original));
  });

  test(
    'adjacent visits to one board merge without losing words or source trims',
    () async {
      final attached = await tools.attachProjectAudio({'selected'}, () => true);
      final track = DirectorNarrationTrack(attached);
      final json = story();
      json['boards'] = [json['boards'][0]];
      for (final scene in json['scenes']) {
        scene['board'] = 'overview';
      }
      final plan = DirectorStoryPlan(json, track);
      expect(plan.scenes.length, 1);
      expect(plan.scenes.single.first, 0);
      expect(plan.scenes.single.last, 3);
      expect(plan.audio.single.duration, 4);
      expect(
        plan.audio.single.clips.map((c) => [c.clip.trimStart, c.clip.trimEnd]),
        [
          [1, 3],
          [4, 6],
        ],
      );
      expect(plan.audio.single.transcript.words.length, 4);
      expect(plan.scenes.single.focusNotes.length, 3);
    },
  );
}
