import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/application/editor_cubit.dart';
import 'package:mbsketch/core/media/application/waveform_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/document/domain/raster_artwork.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/drawing/domain/drawing_geometry.dart';
import 'package:mbsketch/features/script_studio/application/studio_cubit.dart';
import 'package:mbsketch/core/generation/contracts/studio_ai.dart';
import 'package:mbsketch/features/video_director/presentation/director/director_cubit.dart';
import 'package:mbsketch/features/video_director/application/director_tools.dart';
import 'package:mbsketch/features/video_director/application/director_artwork_revision.dart';
import 'package:mbsketch/features/video_director/application/project_director_tools.dart';
import 'package:mbsketch/features/video_director/domain/director_reference.dart';
import 'package:mbsketch/features/video_director/domain/director_protocol.dart';
import 'package:mbsketch/features/video_director/data/director_images.dart';
import 'package:mbsketch/core/generation/contracts/reference_image_ai.dart';

import 'package:mbsketch/features/reference_studio/application/reference_production.dart';

import 'reference_studio_test.dart' show FakeVectorizer;

import 'script_studio_test.dart'
    show FakeStudioAi, MemoryStudioRepository, drawingJson;
import 'scene_sync_cubit_test.dart' show FakeSpeech;
import 'video_director_tools_test.dart' show settleEditor;
import 'video_director_cubit_test.dart' show Sessions, Tools, answer;

Future<Uint8List> referencePng({int color = 0xff2874a6}) async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawRect(
    const ui.Rect.fromLTWH(0, 0, 20, 10),
    ui.Paint()..color = ui.Color(color),
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(20, 10);
  try {
    final data = (await image.toByteData(format: ui.ImageByteFormat.png))!;
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  } finally {
    image.dispose();
    picture.dispose();
  }
}

class RevisionVisualAi extends FakeStudioAi implements VisualStudioAi {
  final images = <Uint8List>[];
  @override
  Future<Map<String, dynamic>> generateVisual({
    required String instructions,
    required String prompt,
    required Map<String, dynamic> schema,
    required String model,
    required Uint8List image,
  }) {
    images.add(image);
    return generate(
      instructions: instructions,
      prompt: prompt,
      schema: schema,
      model: model,
    );
  }
}

class ImageGenerator implements ReferenceImageAi {
  ImageGenerator(this.png);
  final Uint8List png;
  Uint8List? receivedReference, receivedTarget;
  final prompts = <String>[];
  bool enabled = true;
  int? failAt;
  Completer<Uint8List>? pending;
  @override
  Future<bool> available() async => enabled;
  @override
  Future<Uint8List> generate({
    required String model,
    required String prompt,
    required Uint8List reference,
    Uint8List? target,
  }) async {
    receivedReference = reference;
    receivedTarget = target;
    prompts.add(prompt);
    if (prompts.length == failAt) throw StateError('image failed');
    if (pending != null) return pending!.future;
    return png;
  }

  @override
  Future<List<Map<String, dynamic>>> regions({
    required String model,
    required Uint8List image,
  }) async => [
    {'name': 'Left', 'x': 0, 'y': 0, 'width': .5, 'height': 1},
    {'name': 'Right', 'x': .5, 'y': 0, 'width': .5, 'height': 1},
  ];
  @override
  Future<void> cancel() async {}
  @override
  Future<void> close() async {}
}

class ReferenceTools extends Tools implements DirectorReferenceTools {
  ReferenceTools(this.png);
  final Uint8List png;
  List<DirectorReference> refs = [];
  DirectorEditScope scope = DirectorEditScope.request;
  @override
  void setReferences(List<DirectorReference> references) {
    refs = references;
  }

  @override
  void setEditScope(DirectorEditScope next) {
    scope = next;
  }

  @override
  Future<Uint8List> currentSceneImage() async => png;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ArtworkStore art;
  late EditorCubit editor;
  late StudioCubit studio;
  late RevisionVisualAi ai;
  late ProjectDirectorTools tools;
  setUp(() async {
    art = ArtworkStore();
    editor = EditorCubit(
      art,
      project: DoodleProject(
        id: 'saved-project',
        settings: const ProjectSettings(showBrand: false),
        scenes: [
          Scene(
            id: 'scene',
            holdDuration: 2,
            sourceJson: {'UnknownScene': 'keep'},
            graphics: [
              Graphic(
                id: 'sun',
                name: 'Sun شمس',
                svg: '<svg width="100" height="100"><path d="M10 10 L80 80" stroke="#222222" fill="none"/></svg>',
                x: 10,
                y: 20,
                width: 160,
                height: 120,
                duration: 2,
                delay: .5,
                groupId: 'group',
                sourceJson: {'OwnerMetadata': true, 'ManualTiming': 9},
              ),
              Graphic(
                id: 'panel',
                name: 'Panel لوح',
                svg: '<svg width="100" height="100"><path d="M20 20 L70 70" stroke="#222222" fill="none"/></svg>',
                x: 220,
                y: 30,
                duration: 3,
                groupId: 'group',
              ),
              Graphic(
                id: 'title',
                text: 'Solar الطاقة',
                fontSize: 32,
                font: 'Noto Sans',
                color: 0xff123456,
              ),
              Graphic(
                id: 'link',
                sourceJson: {
                  'FlutterConnection': {
                    'from': 'sun',
                    'to': 'panel',
                    'arrow': true,
                  },
                },
              ),
            ],
          ),
          Scene(id: 'untouched'),
        ],
      ),
    );
    ai = RevisionVisualAi();
    studio = StudioCubit(
      repository: MemoryStudioRepository(),
      ai: ai,
      projectId: 'saved-project:director',
      size: editor.state.project.settings.size,
      artworks: art,
    );
    await studio.load();
    tools = ProjectDirectorTools(
      editor: editor,
      studio: studio,
      speech: FakeSpeech(),
      waveforms: WaveformRepository(),
      save: () async => true,
      export: () async {},
    );
  });
  tearDown(() async {
    await settleEditor(editor);
    await studio.close();
    await editor.close();
    art.dispose();
  });
  Future<Map<String, dynamic>> revise(
    List<String> ids, {
    List<Map<String, dynamic>> edits = const [],
    bool Function()? active,
    String? artworkMode,
  }) async => (await tools.execute(
    DirectorCommand('', 'revise_elements', {
      'sceneId': 'scene',
      'ids': ids,
      'instruction': 'Improve defining details; use the attached style.',
      'edits': edits,
      'artworkMode': ?artworkMode,
    }),
    tools.captureVersion(),
    active ?? () => true,
    (_) {},
  )).data;

  test('saved vectors and native text/connector style commit atomically, preserving IDs, metadata, geometry, fonts and timing', () async {
    final source = editor.state.project;
    ai.answers.addAll([drawingJson(), drawingJson()]);
    final result = await revise(
      ['sun', 'panel'],
      edits: [
        {'graphicId': 'title', 'property': 'color', 'value': '#2874A6'},
        {'graphicId': 'title', 'property': 'bold', 'value': true},
        {'graphicId': 'link', 'property': 'color', 'value': '#367C48'},
      ],
    );
    expect(result['ok'], true, reason: result.toString());
    await settleEditor(editor);
    final next = editor.state.project;
    expect(identical(next.scenes.last, source.scenes.last), true);
    expect(next.scenes.first.holdDuration, 2);
    expect(next.scenes.first.sourceJson, source.scenes.first.sourceJson);
    for (var i = 0; i < 2; i++) {
      final before = source.scenes.first.graphics[i],
          after = next.scenes.first.graphics[i];
      expect(after.svg, isNot(before.svg));
      expect(
        [
          after.id,
          after.name,
          after.x,
          after.y,
          after.width,
          after.height,
          after.rotation,
          after.duration,
          after.delay,
          after.groupId,
        ],
        [
          before.id,
          before.name,
          before.x,
          before.y,
          before.width,
          before.height,
          before.rotation,
          before.duration,
          before.delay,
          before.groupId,
        ],
      );
      for (final key in before.sourceJson.keys) {
        expect(after.sourceJson[key], before.sourceJson[key]);
      }
    }
    expect(next.scenes.first.graphics[2].text, 'Solar الطاقة');
    expect(
      next.scenes.first.graphics[2].font,
      source.scenes.first.graphics[2].font,
    );
    expect(next.scenes.first.graphics[3].svg, contains('stroke="#367C48"'));
    expect(
      next.scenes.first.graphics[3].rect,
      source.scenes.first.graphics[3].rect,
    );
    expect(DoodleProject.decode(next.encode()).toJson(), next.toJson());
    editor.undo();
    await settleEditor(editor);
    expect(identical(editor.state.project, source), true);
    expect(editor.canUndo, false);
    editor.redo();
    await settleEditor(editor);
    expect(editor.state.project.toJson(), next.toJson());
    expect(
      (jsonDecode(ai.prompts.first) as Map)['previousDrawing'],
      source.scenes.first.graphics.first.svg,
    );
  });

  test('selected-only scope rejects other elements before inference and rejects selection changes during revision', () async {
    editor.change(
      editor.state.project.copyWith(
        scenes: [
          editor.state.scene.copyWith(
            graphics: [
              for (final g in editor.state.scene.graphics)
                g.copyWith(clearGroup: true),
            ],
          ),
          editor.state.project.scenes.last,
        ],
      ),
      history: false,
    );
    await settleEditor(editor);
    editor.selectGraphics({'sun'});
    tools.setEditScope(DirectorEditScope.selection);
    expect((await revise(['panel']))['ok'], false);
    expect(ai.prompts, isEmpty);
    ai.pending = Completer<Map<String, dynamic>>();
    final source = editor.state.project;
    final pending = revise(['sun']);
    while (ai.prompts.isEmpty) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    editor.selectGraphics({'panel'});
    ai.pending!.complete(drawingJson());
    expect((await pending)['ok'], false);
    expect(identical(editor.state.project, source), true);
  });

  test('later invalid generated drawing leaves first candidate and native text edits uncommitted', () async {
    final source = editor.state.project;
    ai.answers.addAll([
      drawingJson(),
      {'paths': []},
    ]);
    expect(
      (await revise(
        ['sun', 'panel'],
        edits: [
          {'graphicId': 'title', 'property': 'bold', 'value': true},
        ],
      ))['ok'],
      false,
    );
    expect(identical(editor.state.project, source), true);
    expect(editor.canUndo, false);
  });

  test(
    'cancelled inference leaves document and Undo history unchanged',
    () async {
      final source = editor.state.project;
      var active = true;
      ai.pending = Completer<Map<String, dynamic>>();
      final pending = revise(['sun'], active: () => active);
      while (ai.prompts.isEmpty) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      active = false;
      ai.pending!.complete(drawingJson());
      expect((await pending)['ok'], false);
      expect(identical(editor.state.project, source), true);
      expect(editor.canUndo, false);
    },
  );

  test('unchanged revision adds no Undo step and scene scope rejects another scene', () async {
    final source = editor.state.project;
    ai.answers.addAll([drawingJson(), drawingJson()]);
    expect((await revise(['sun']))['ok'], true);
    await settleEditor(editor);
    final result = await revise(['sun']);
    expect(result['changed'], false);
    expect(result['undoSteps'], 0);
    editor.undo();
    await settleEditor(editor);
    expect(identical(editor.state.project, source), true);
    tools.setEditScope(DirectorEditScope.scene);
    final rejected = await tools.execute(
      DirectorCommand('', 'edit_scene', {
        'sceneId': 'scene',
        'edits': [
          {'graphicId': 'title', 'property': 'bold', 'value': true},
        ],
      }),
      tools.captureVersion(),
      () => true,
      (_) {},
    );
    expect(rejected.data['ok'], true);
    await settleEditor(editor);
    editor.selectScene(1);
    final other = await tools.execute(
      DirectorCommand('', 'revise_elements', {
        'sceneId': 'scene',
        'ids': ['sun'],
        'instruction': 'Refine',
      }),
      tools.captureVersion(),
      () => true,
      (_) {},
    );
    expect(other.data['ok'], false);
    expect(ai.prompts.length, 2);
  });

  test('image size and pixel limits reject inputs before allocating decoded pixels', () async {
    const images = DirectorImages();
    await expectLater(
      images.normalize(
        DirectorImageRole.style,
        'big.png',
        Uint8List(directorImageByteLimit + 1),
      ),
      throwsFormatException,
    );
    final png = await referencePng();
    final oversized = Uint8List.fromList(png);
    ByteData.sublistView(oversized).setUint32(16, 5000);
    ByteData.sublistView(oversized).setUint32(20, 5000);
    await expectLater(
      images.normalize(DirectorImageRole.style, 'pixels.png', oversized),
      throwsFormatException,
    );
  });

  test('selection scope protects legacy redraw, ordering and whole-scene commands too', () async {
    editor.selectGraphics({'title'});
    tools.setEditScope(DirectorEditScope.selection);
    final source = editor.state.project;
    final commands = [
      DirectorCommand('', 'redraw_element', {
        'sceneId': 'scene',
        'graphicId': 'sun',
        'instruction': 'Refine',
      }),
      DirectorCommand('', 'move_layers', {
        'sceneId': 'scene',
        'ids': ['sun'],
        'placement': 'last',
      }),
      DirectorCommand('', 'edit_scene', {
        'sceneId': 'scene',
        'name': 'Changed',
      }),
      DirectorCommand('', 'edit_scene', {
        'sceneId': 'scene',
        'edits': [
          {'graphicId': 'sun', 'property': 'width', 'value': 200},
        ],
      }),
      DirectorCommand('', 'reorder_scenes', {
        'ids': ['untouched', 'scene'],
      }),
      DirectorCommand('', 'synchronize_scene', {'sceneId': 'scene'}),
    ];
    for (final command in commands) {
      final result = await tools.execute(
        command,
        tools.captureVersion(),
        () => true,
        (_) {},
      );
      expect(result.data['ok'], false, reason: command.action);
    }
    expect(ai.prompts, isEmpty);
    expect(identical(editor.state.project, source), true);
  });

  test('duplicate, unknown, native and locked targets are rejected before inference', () async {
    for (final ids in [
      ['sun', 'sun'],
      ['unknown'],
      ['title'],
      ['link'],
    ]) {
      expect((await revise(ids))['ok'], false);
    }
    editor.change(
      editor.state.project.copyWith(
        scenes: [
          editor.state.scene.copyWith(
            graphics: [
              for (final g in editor.state.scene.graphics)
                g.id == 'sun' ? g.copyWith(locked: true) : g,
            ],
          ),
          editor.state.project.scenes.last,
        ],
      ),
    );
    expect((await revise(['sun']))['ok'], false);
    expect(ai.prompts, isEmpty);
  });

  test('embedded SVG lettering and images are preserved by rejecting path-only regeneration before inference', () async {
    for (final embedded in [
      '<text x="10" y="20">Solar الطاقة</text>',
      '<image href="data:image/png;base64,${base64Encode(await referencePng())}" width="10" height="10"/>',
    ]) {
      final graphic = editor.state.scene.graphics.first.copyWith(
        svg:
            '<svg width="100" height="100"><path d="M10 10 L80 80"/>$embedded</svg>',
      );
      editor.change(
        editor.state.project.copyWith(
          scenes: [
            editor.state.scene.copyWith(
              graphics: [graphic, ...editor.state.scene.graphics.skip(1)],
            ),
            editor.state.project.scenes.last,
          ],
        ),
        history: false,
      );
      await settleEditor(editor);
      final source = editor.state.project;
      final result = await revise(['sun']);
      expect(
        result['reason'],
        'embedded_text_or_image_requires_preserving_native_content',
      );
      expect(ai.prompts, isEmpty);
      expect(identical(editor.state.project, source), true);
    }
  });

  test('a later image with protected reveal regions rejects the batch before any inference', () async {
    final protected = Graphic(
      id: 'cutout',
      sourceJson: {
        rasterArtworkKey: {
          'bytes': base64Encode(await referencePng()),
          'contours': [
            [0, 0, 1, 1],
          ],
        },
      },
    );
    editor.change(
      editor.state.project.copyWith(
        scenes: [
          editor.state.scene.copyWith(
            graphics: [...editor.state.scene.graphics, protected],
          ),
          editor.state.project.scenes.last,
        ],
      ),
      history: false,
    );
    await settleEditor(editor);
    final source = editor.state.project;
    final result = await revise(['sun', 'cutout']);
    expect(result['reason'], 'image_has_protected_reveal_regions');
    expect(ai.prompts, isEmpty);
    expect(identical(editor.state.project, source), true);
  });

  test('saved artwork revisions share acceptance of valid horizontal and vertical stroke viewport notices', () async {
    ai.answers.add({
      'paths': [
        {'d': 'M10 10 L90 10', 'stroke': '#176B67', 'fill': 'none', 'width': 2},
        {'d': 'M90 10 L90 90', 'stroke': '#176B67', 'fill': 'none', 'width': 2},
        {'d': 'M10 10 L10 90', 'stroke': '#176B67', 'fill': 'none', 'width': 2},
      ],
    });
    final result = await revise(['panel']);
    expect(result['ok'], true, reason: result.toString());
    expect(
      editor.state.scene.graphics.firstWhere((g) => g.id == 'panel').svg,
      contains('M90 10 L90 90'),
    );
  });

  test(
    'style image reaches each vector revision with current target pixels',
    () async {
      final ref = await const DirectorImages().normalize(
        DirectorImageRole.style,
        'style.png',
        await referencePng(),
      );
      tools.setReferences([ref]);
      ai.answers.addAll([drawingJson(), drawingJson()]);
      expect(
        (await revise(['sun', 'panel'], artworkMode: 'vector'))['ok'],
        true,
      );
      expect(ai.images.length, 2);
      for (final prompt in ai.prompts) {
        expect(prompt, contains('style reference'));
      }
      for (final image in ai.images) {
        expect(rasterDimensions(image), const ui.Size(1024, 1024));
      }
    },
  );

  test('reference images are bounded, immutable, separately labelled and absent from persisted conversation', () async {
    final png = await referencePng();
    final visual = RevisionVisualAi()..answers.add(answer('finish'));
    final provider = ReferenceTools(png), sessions = Sessions();
    final director = DirectorCubit(
      projectId: 'p',
      ai: visual,
      tools: provider,
      repository: sessions,
      model: () => 'test',
      effort: () => 'low',
    );
    await director.load();
    await director.attachImage(DirectorImageRole.style, 'style.png', png);
    await director.attachImage(DirectorImageRole.target, 'target.png', png);
    expect(director.state.references.length, 2);
    expect(
      () => director.state.references.first.png[0] = 0,
      throwsUnsupportedError,
    );
    director.setEditScope(DirectorEditScope.selection);
    expect(provider.scope, DirectorEditScope.selection);
    await director.send('Change only the pictured subject');
    expect(visual.prompts.single, contains('style: style.png'));
    expect(visual.prompts.single, contains('target: target.png'));
    expect(visual.images.single, isNotEmpty);
    expect(
      jsonEncode(sessions.session!.toJson()),
      isNot(contains(base64Encode(png))),
    );
    director.removeImage(DirectorImageRole.target);
    expect(provider.refs.single.role, DirectorImageRole.style);
    await director.attachImage(
      DirectorImageRole.target,
      'invalid.png',
      Uint8List(25),
    );
    expect(director.state.error, isNotEmpty);
    expect(provider.refs.single.role, DirectorImageRole.style);
    await director.close();
    await visual.close();
  });

  test('ordinary imported raster revision uses actual target and preserves layout and unrelated source fields', () async {
    final original = await referencePng(),
        revised = await referencePng(color: 0xff367c48);
    final generator = ImageGenerator(revised);
    final revision = DirectorArtworkRevision(ai, art, images: generator);
    final g = Graphic(
      id: 'image',
      x: 4,
      y: 8,
      width: 200,
      height: 100,
      duration: 4,
      sourceJson: {
        rasterArtworkKey: {'bytes': base64Encode(original)},
        'Unknown': 'keep',
      },
    );
    final style = DirectorReference(
      DirectorImageRole.style,
      'style.png',
      original,
    );
    final next = await revision.revise(
      g,
      instruction: 'Refine',
      model: 'test',
      effort: 'low',
      style: 'Whiteboard Classic',
      reference: style,
    );
    expect(next.id, g.id);
    expect(next.rect, g.rect);
    expect(next.duration, g.duration);
    expect(next.sourceJson['Unknown'], 'keep');
    expect(rasterBytes(rasterArtwork(next)!), revised);
    expect(generator.receivedReference, original);
    expect(generator.receivedTarget, isNotEmpty);
  });

  test('style reference uses textured image generation per vector; explicit vectors remain supported', () async {
    final png = await referencePng(color: 0xff367c48);
    final generator = ImageGenerator(png);
    final original = editor.state.project;
    tools = ProjectDirectorTools(
      editor: editor,
      studio: studio,
      speech: FakeSpeech(),
      waveforms: WaveformRepository(),
      save: () async => true,
      export: () async {},
      artworkRevision: DirectorArtworkRevision(ai, art, images: generator),
    );
    final ref = DirectorReference(DirectorImageRole.style, 'texture.png', png);
    tools.setReferences([ref]);
    final result = await revise(['sun', 'panel']);
    expect(result['ok'], true, reason: result.toString());
    await settleEditor(editor);
    expect(generator.prompts.length, 2);
    expect(generator.receivedReference, ref.png);
    expect(generator.receivedTarget, isNotEmpty);
    expect(
      ai.prompts,
      isEmpty,
      reason: 'Never silently flatten texture to SVG',
    );
    for (var i = 0; i < 2; i++) {
      final before = original.scenes.first.graphics[i];
      final after = editor.state.scene.graphics[i];
      expect(
        after.svg,
        before.svg,
        reason: 'Original vector retained for Undo/compatibility',
      );
      expect(after.rect, before.rect);
      expect(after.duration, before.duration);
      expect(after.delay, before.delay);
      expect(after.groupId, before.groupId);
      expect(rasterBytes(rasterArtwork(after)!), png);
      for (final key in before.sourceJson.keys) {
        expect(after.sourceJson[key], before.sourceJson[key]);
      }
    }
    expect(
      editor.state.scene.graphics.skip(2).map((g) => g.toJson()),
      original.scenes.first.graphics.skip(2).map((g) => g.toJson()),
    );
    final redraw = await tools.execute(
      DirectorCommand('', 'redraw_element', {
        'sceneId': 'scene',
        'graphicId': 'sun',
        'instruction': 'Redraw',
      }),
      tools.captureVersion(),
      () => true,
      (_) {},
    );
    expect(
      redraw.data['ok'],
      false,
      reason: 'Legacy vector redraw must not hide raster changes behind retained SVG',
    );
    expect(ai.prompts, isEmpty);
    final saved = editor.state.project.encode();
    expect(DoodleProject.decode(saved).encode(), saved);
    editor.undo();
    await settleEditor(editor);
    expect(identical(editor.state.project, original), true);
    expect(editor.canUndo, false);
    editor.redo();
    await settleEditor(editor);
    expect(editor.state.project.encode(), saved);
  });

  test('unavailable image service refuses style matching without simplified fallback or partial commit', () async {
    tools.setReferences([
      DirectorReference(
        DirectorImageRole.style,
        'texture.png',
        await referencePng(),
      ),
    ]);
    final original = editor.state.project;
    final result = await revise(['sun']);
    expect(result['ok'], false);
    expect(result['reason'], contains('image generation is unavailable'));
    expect(ai.prompts, isEmpty);
    expect(identical(editor.state.project, original), true);
    expect(editor.canUndo, false);
  });

  test('later image failure and cancelled image generation leave complete revision batch uncommitted', () async {
    final png = await referencePng();
    final generator = ImageGenerator(png)..failAt = 2;
    tools = ProjectDirectorTools(
      editor: editor,
      studio: studio,
      speech: FakeSpeech(),
      waveforms: WaveformRepository(),
      save: () async => true,
      export: () async {},
      artworkRevision: DirectorArtworkRevision(ai, art, images: generator),
    );
    tools.setReferences([
      DirectorReference(DirectorImageRole.style, 'texture.png', png),
    ]);
    final original = editor.state.project;
    expect(
      (await revise(
        ['sun', 'panel'],
        edits: [
          {'graphicId': 'title', 'property': 'bold', 'value': true},
        ],
      ))['ok'],
      false,
    );
    expect(identical(editor.state.project, original), true);
    expect(editor.canUndo, false);
    generator.failAt = null;
    generator.pending = Completer();
    var active = true;
    final work = revise(['sun'], active: () => active);
    while (generator.prompts.length < 3) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    active = false;
    generator.pending!.complete(png);
    expect((await work)['ok'], false);
    expect(identical(editor.state.project, original), true);
    expect(editor.canUndo, false);
  });

  test('creation applies reference texture before one atomic commit and reports styled IDs to prevent repeat restyling', () async {
    final png = await referencePng();
    final generator = ImageGenerator(png);
    tools = ProjectDirectorTools(
      editor: editor,
      studio: studio,
      speech: FakeSpeech(),
      waveforms: WaveformRepository(),
      save: () async => true,
      export: () async {},
      artworkRevision: DirectorArtworkRevision(ai, art, images: generator),
      visualProduction: ReferenceProduction(
        planner: ai,
        images: generator,
        vectorizer: FakeVectorizer(),
      ),
    );
    tools.setReferences([
      DirectorReference(DirectorImageRole.style, 'texture.png', png),
    ]);
    final original = editor.state.project;
    ai.answers.add({
      'scenes': [
        {
          'title': 'Backups',
          'prompt': 'A complete textured backup scene',
          'firstWord': 0,
          'lastWord': 3,
        },
      ],
    });
    final result = await tools.execute(
      DirectorCommand('', 'create_video', {
        'script': 'Back up files safely.',
        'brief': 'Textured shaded illustration',
      }),
      tools.captureVersion(),
      () => true,
      (_) {},
    );
    expect(result.data['ok'], true, reason: result.data.toString());
    await settleEditor(editor);
    expect(generator.prompts.length, 1);
    expect(result.data['referenceStyledGraphicIds'], hasLength(2));
    expect(result.data['productionPipeline'], 'referenceStudio');
    expect(
      editor.state.project.scenes.take(original.scenes.length),
      original.scenes,
    );
    expect(
      editor
          .state
          .project
          .scenes
          .last
          .graphics
          .first
          .sourceJson['FlutterReferenceSource'],
      isNotNull,
    );
    editor.undo();
    await settleEditor(editor);
    expect(identical(editor.state.project, original), true);
    expect(editor.canUndo, false);
  });

  test('creation with unavailable reference generation fails before planning or changing the document', () async {
    final png = await referencePng();
    final generator = ImageGenerator(png)..enabled = false;
    tools = ProjectDirectorTools(
      editor: editor,
      studio: studio,
      speech: FakeSpeech(),
      waveforms: WaveformRepository(),
      save: () async => true,
      export: () async {},
      artworkRevision: DirectorArtworkRevision(ai, art, images: generator),
      visualProduction: ReferenceProduction(
        planner: ai,
        images: generator,
        vectorizer: FakeVectorizer(),
      ),
    );
    tools.setReferences([
      DirectorReference(DirectorImageRole.style, 'texture', png),
    ]);
    final original = editor.state.project;
    final result = await tools.execute(
      DirectorCommand('', 'create_video', {
        'script': 'Back up files safely.',
        'brief': 'Match texture',
      }),
      tools.captureVersion(),
      () => true,
      (_) {},
    );
    expect(result.data['ok'], false);
    expect(ai.prompts, isEmpty);
    expect(generator.prompts, isEmpty);
    expect(identical(editor.state.project, original), true);
    expect(editor.canUndo, false);
  });

  test(
    'late reference image failure leaves all new scenes uncommitted',
    () async {
      final png = await referencePng();
      final generator = ImageGenerator(png)..failAt = 2;
      tools = ProjectDirectorTools(
        editor: editor,
        studio: studio,
        speech: FakeSpeech(),
        waveforms: WaveformRepository(),
        save: () async => true,
        export: () async {},
        artworkRevision: DirectorArtworkRevision(ai, art, images: generator),
        visualProduction: ReferenceProduction(
          planner: ai,
          images: generator,
          vectorizer: FakeVectorizer(),
        ),
      );
      tools.setReferences([
        DirectorReference(DirectorImageRole.style, 'texture', png),
      ]);
      ai.answers.add({
        'scenes': [
          {
            'title': 'Backups',
            'prompt': 'Complete first scene',
            'firstWord': 0,
            'lastWord': 1,
          },
          {
            'title': 'Safety',
            'prompt': 'Complete second scene',
            'firstWord': 2,
            'lastWord': 3,
          },
        ],
      });
      final original = editor.state.project;
      final result = await tools.execute(
        DirectorCommand('', 'create_video', {
          'script': 'Back up files safely.',
          'brief': 'Match texture',
        }),
        tools.captureVersion(),
        () => true,
        (_) {},
      );
      expect(result.data['ok'], false);
      expect(generator.prompts, hasLength(2));
      expect(identical(editor.state.project, original), true);
      expect(editor.canUndo, false);
    },
  );

  test('textured pen subjects retain original SVG but do not expose ineffective vector stroke edits', () async {
    final png = await referencePng();
    final original = Graphic(
      svg: '<svg width="100" height="100" data-mbsketch-reveal="centerline"><path d="M10 10 L80 80" stroke="#222222" stroke-width="2" fill="none"/></svg>',
      duration: 2,
    );
    expect(DrawingGeometry.canEditStyle(original), true);
    final revision = DirectorArtworkRevision(
      ai,
      art,
      images: ImageGenerator(png),
    );
    final candidate = await revision.revise(
      original,
      instruction: 'Match texture',
      model: 'test',
      effort: 'low',
      style: 'Whiteboard Classic',
      reference: DirectorReference(DirectorImageRole.style, 'texture', png),
    );
    expect(candidate.svg, original.svg);
    expect(rasterArtwork(candidate), isNotNull);
    expect(DrawingGeometry.canEditStyle(candidate), false);
    expect(
      identical(DrawingGeometry.withColor(candidate, 0xff123456), candidate),
      true,
    );
    expect(identical(DrawingGeometry.withWidth(candidate, 5), candidate), true);
    expect(
      DrawingGeometry.withColor(original, 0xff123456).svg,
      contains('#123456'),
    );
    expect(DrawingGeometry.withWidth(original, 5).svg, isNot(original.svg));
  });
}
