import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/rendering/export_timeline.dart';
import 'package:mbsketch/features/script_studio/domain/sessions/studio_cubit.dart';
import 'package:mbsketch/features/script_studio/domain/studio_document.dart';
import 'package:mbsketch/features/script_studio/domain/studio_starter_art.dart';

import 'package:mbsketch/features/script_studio/domain/studio_artwork_validation.dart';

import 'script_studio_test.dart';

StudioScene exampleBoard() {
  final items = <StudioElement>[
    StudioElement.fromJson({
      ...elementJson(kind: 'text'),
      'text': 'Without Pub?',
      'textRole': 'title',
    }),
  ];
  final links = <StudioLink>[];
  for (final concept in [
    'project-window',
    'network-globe',
    'storage-database',
    'url-link',
    'state-gear',
  ]) {
    final a = studioStarterArt.singleWhere((a) => a.element.concept == concept);
    final index = items.length;
    items.add(a.element.withAsset(a.id));
    items.add(
      StudioElement.fromJson({
        ...elementJson(kind: 'text'),
        'concept': '$concept-caption',
        'text': a.element.name,
        'parent': index,
      }),
    );
    if (index != 1) links.add(StudioLink(index, 1));
  }
  return composeStudioScene(
    StudioScene(
      title: 'Without Pub?',
      narration:
          'A project uses networking, storage, URLs and state management.',
      visual: 'Project at the center with four related needs.',
      layout: 'hub',
      links: links,
      elements: items,
    ),
    16 / 9,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'improve composition sends a single revision for the current scene',
    () async {
      final scene = exampleBoard();
      final repo = MemoryStudioRepository()
        ..draft = StudioDocument(scenes: [scene]);
      final ai = FakeStudioAi()..answers.add(planJson());
      final art = ArtworkStore();
      final cubit = StudioCubit(
        repository: repo,
        ai: ai,
        projectId: 'review',
        size: const Size(960, 540),
        artworks: art,
      );
      addTearDown(() async {
        await cubit.close();
        await art.dispose();
      });
      await cubit.load();
      await cubit.improveComposition();
      final prompt = jsonDecode(ai.prompts.single);
      expect(prompt['scene']['id'], scene.id);
      expect(
        prompt['revision'],
        contains('preserving narration, language and meaning'),
      );
      expect(
        prompt['revision'],
        endsWith('Do not invent facts or additional claims.'),
      );
      expect(cubit.state.busy, isFalse);
    },
  );
  test('built-in layout capacity counts drawings but ignores captions', () {
    final source = exampleBoard();
    final drawing = source.elements.firstWhere((item) => !item.isText);
    final seven = source.withElements([...source.elements, drawing, drawing]);
    expect(seven.fitsBuiltInLayout, isTrue);
    final eight = seven.withElements([...seven.elements, drawing]);
    expect(eight.fitsBuiltInLayout, isFalse);
    expect(composeStudioScene(eight, 16 / 9), same(eight));
  });
  test('automatic layouts retain separate bilingual headings above the drawings without changing free or single-heading scenes', () {
    final source = exampleBoard();
    for (final count in [2, 3, 6]) {
      final headings = [
        for (var i = 0; i < count; i++)
          StudioElement.fromJson({
            ...source.elements.first.toJson(),
            'concept': 'heading-$i',
            'text': i.isEven ? 'الطاقة الشمسية' : 'Solar power',
          }),
      ];
      final elements = [
        ...headings,
        ...source.elements.where((e) => !e.isText),
      ];
      for (final aspect in [.56, 1.0, 1.78]) {
        for (final layout in ['hub', 'process', 'comparison']) {
          final scene = StudioScene(
            title: source.title,
            narration: source.narration,
            visual: source.visual,
            layout: layout,
            elements: elements,
          );
          final next = composeStudioScene(scene, aspect);
          expect(next.elements.length, elements.length);
          expect(
            next.elements.map((e) => e.concept),
            elements.map((e) => e.concept),
          );
          expect(
            next.elements.map((e) => e.seconds),
            elements.map((e) => e.seconds),
          );
          expect(next.narration, source.narration);
          final titles = next.elements.take(count).toList();
          for (var i = 1; i < count; i++) {
            expect(
              titles[i].y,
              greaterThan(titles[i - 1].y + titles[i - 1].height),
            );
          }
          final titleBottom = titles.last.y + titles.last.height;
          for (final drawing in next.elements.skip(count)) {
            expect(drawing.y, greaterThan(titleBottom));
            expect(drawing.y + drawing.height, lessThanOrEqualTo(1));
          }
          expect(StudioScene.fromJson(next.toJson()).toJson(), next.toJson());
        }
      }
      final free = StudioScene(
        title: source.title,
        narration: source.narration,
        visual: source.visual,
        elements: elements,
      );
      expect(composeStudioScene(free, 1.78), same(free));
    }
    expect(composeStudioScene(source, 16 / 9).toJson(), source.toJson());
  });
  test('multiline examples gain caption space without changing single-line or saved free layouts', () {
    final board = exampleBoard();
    final index = board.elements.indexWhere((e) => e.isText && e.parent >= 0);
    final old = board.elements[index];
    final elements = [...board.elements];
    elements[index] = StudioElement.fromJson({
      ...old.toJson(),
      'text': 'Storage\nsqflite · SQLite\nshared_preferences · preferences',
    });
    final composed = composeStudioScene(board.withElements(elements), 16 / 9);
    expect(composed.elements[index].height, closeTo(.12, 1e-9));
    expect(old.height, closeTo(.07, 1e-9));
    expect(composed.elements[index].text, elements[index].text);
    expect(composed.narration, board.narration);
    final free = StudioScene(
      title: board.title,
      narration: board.narration,
      visual: board.visual,
      elements: elements,
    );
    expect(identical(composeStudioScene(free, 16 / 9), free), true);
  });

  test(
    'updated built-ins preserve stored artwork and approved library priority',
    () async {
      final original = sampleAsset();
      final saved = StudioAsset(
        element: StudioElement.fromJson({
          ...original.element.toJson(),
          'concept': 'thinking-developer',
        }),
        svg: original.svg,
        id: studioHash('$sketchStudioStyle\n${original.svg}'),
        style: sketchStudioStyle,
        model: 'user-approved',
        createdAt: original.createdAt,
      );
      final repo = MemoryStudioRepository()..approved = [saved];
      final art = ArtworkStore();
      final cubit = StudioCubit(
        repository: repo,
        ai: FakeStudioAi(),
        projectId: 'preserve-art',
        size: const Size(960, 540),
        artworks: art,
      );
      await cubit.load();
      expect(
        cubit.availableAssets
            .where((a) => a.element.concept == 'thinking-developer')
            .single
            .svg,
        saved.svg,
      );
      expect(StudioAsset.fromJson(saved.toJson()).svg, saved.svg);
      expect(
        studioStarterArt
            .singleWhere((a) => a.element.concept == 'thinking-developer')
            .id,
        isNot(saved.id),
      );
      expect(
        studioStarterArt.any((a) => a.element.concept == 'thought-bubble'),
        true,
      );
      await cubit.close();
      art.dispose();
    },
  );

  test('composition review flags sparse relationships and preserves detailed drawing limits', () {
    final crowded = StudioScene(
      title: 'Review',
      narration: 'Narration',
      visual: 'Review',
      elements: [
        for (var i = 0; i < 3; i++)
          StudioElement.fromJson({
            ...elementJson(),
            'width': .06,
            'height': .06,
          }),
        StudioElement.fromJson({
          ...elementJson(kind: 'text'),
          'textRole': 'title',
          'height': .3,
        }),
      ],
    );
    final warnings = studioCompositionWarnings(crowded);
    expect(
      warnings,
      contains('Review how the drawings relate; no connections are defined.'),
    );
    expect(warnings, contains('The heading may dominate the board.'));
    expect(warnings, contains('Some drawings may be too small to read.'));
    expect(
      warnings,
      contains('Some elements overlap. Check that the overlap is intentional.'),
    );
    final stroke = (drawingJson()['paths'] as List).single;
    expect(
      StudioAsset.fromDrawing(sampleAsset().element, {
        'paths': List.filled(128, stroke),
      }).svg,
      isNotEmpty,
    );
    expect(
      () => StudioAsset.fromDrawing(sampleAsset().element, {
        'paths': List.filled(129, stroke),
      }),
      throwsFormatException,
    );
  });

  test('explicit revised asset choice replaces an older same-concept drawing without changing its saved source', () async {
    final preferred = studioStarterArt.first;
    final old = StudioAsset.fromDrawing(
      preferred.element,
      drawingJson(),
      style: sketchStudioStyle,
    );
    final scene = StudioScene(
      title: 'Project',
      narration: 'A project',
      visual: 'A project window',
      elements: [preferred.element.withAsset(old.id)],
    );
    final repo = MemoryStudioRepository()
      ..draft = StudioDocument(
        design: const StudioDesign(style: sketchStudioStyle),
        plannedStyle: sketchStudioStyle,
        scenes: [scene],
        assets: {old.id: old},
      );
    final ai = FakeStudioAi()
      ..answers.add({
        'summary': 'Project',
        'scenes': [
          scene.withElements([
            preferred.element.withAsset(preferred.id),
          ]).toJson(),
        ],
      });
    final art = ArtworkStore();
    final c = StudioCubit(
      repository: repo,
      ai: ai,
      projectId: 'variant',
      size: const Size(960, 540),
      artworks: art,
    );
    addTearDown(() async {
      await c.close();
      await art.dispose();
    });
    await c.load();
    await c.reviseScene('Use the supplied project window.');
    expect(c.state.scene!.elements.single.assetId, preferred.id);
    expect(old.id, isNot(preferred.id));
    expect(old.svg, contains('M10 60'));
    expect(ai.prompts.length, 1);
  });
  test('new layouts preserve narration, captions and relationship identities while legacy positions stay unchanged', () {
    final old = StudioScene.fromJson({
      ...((planJson()['scenes'] as List).first as Map),
      'id': 'old',
    });
    expect(composeStudioScene(old, 16 / 9), same(old));
    final scene = exampleBoard();
    expect(scene.links.length, 4);
    expect(studioCompositionWarnings(scene), isEmpty);
    final restored = StudioScene.fromJson(
      jsonDecode(jsonEncode(scene.toJson())),
    );
    expect(restored.toJson(), scene.toJson());
    for (final aspect in [.56, 1.0, 1.78]) {
      for (final layout in ['hub', 'process', 'comparison']) {
        final arranged = composeStudioScene(
          StudioScene.fromJson({...scene.toJson(), 'layout': layout}),
          aspect,
        );
        expect(arranged.narration, scene.narration);
        expect(
          arranged.elements.map((e) => e.text),
          scene.elements.map((e) => e.text),
        );
        for (final e in arranged.elements) {
          expect(e.x + e.width, lessThanOrEqualTo(1));
          expect(e.y + e.height, lessThanOrEqualTo(1));
        }
      }
    }
    expect(
      () => StudioScene.fromJson({
        ...scene.toJson(),
        'links': [
          {'from': 99, 'to': 1, 'arrow': false},
        ],
      }),
      throwsFormatException,
    );
    final bad = scene.toJson();
    ((bad['elements'] as List)[2] as Map)['parent'] = 2;
    expect(() => StudioScene.fromJson(bad), throwsFormatException);
  });

  test('built-in artwork renders, connectors follow moves and survive project save, undo and duplication', () async {
    final art = ArtworkStore();
    addTearDown(art.dispose);
    for (final asset in studioStarterArt) {
      final loaded = await art.load(Graphic(svg: asset.svg));
      validateStudioArtwork(loaded);
      expect(loaded.paths, isNotEmpty);
      expect(loaded.size.aspectRatio, closeTo(asset.naturalAspect, .04));
    }
    final board = exampleBoard();
    final doc = StudioDocument(
      scenes: [board],
      assets: {for (final a in studioStarterArt) a.id: a},
    );
    final scene = doc.buildScene(board, const Size(960, 540));
    expect(scene.holdDuration, 2);
    final link = scene.graphics.firstWhere(
      (g) => g.sourceJson.containsKey('FlutterConnection'),
    );
    final moved = scene.copyWith(
      graphics: scene.graphics
          .map(
            (g) => g.id.endsWith('element-1')
                ? g.copyWith(x: g.x + 30, rotation: math.pi / 8)
                : g,
          )
          .toList(),
    );
    expect(
      moved.graphics.firstWhere((g) => g.id == link.id).svg,
      isNot(link.svg),
    );
    final restored = Scene.fromJson(jsonDecode(jsonEncode(moved.toJson())));
    expect(
      restored.graphics.firstWhere((g) => g.id == link.id).svg,
      moved.graphics.firstWhere((g) => g.id == link.id).svg,
    );
    final editor = EditorCubit(art, project: DoodleProject(scenes: [scene]));
    editor.replaceScene(moved);
    editor.undo();
    expect(
      editor.state.scene.graphics.firstWhere((g) => g.id == link.id).svg,
      link.svg,
    );
    editor.selectAll();
    editor.copy();
    editor.paste();
    expect(editor.state.scene.graphics.length, scene.graphics.length * 2);
    final pastedIds = editor.state.selection;
    for (final g in editor.state.scene.graphics.where(
      (g) =>
          pastedIds.contains(g.id) &&
          g.sourceJson.containsKey('FlutterConnection'),
    )) {
      final connection = g.sourceJson['FlutterConnection'] as Map;
      expect(pastedIds.contains(connection['from']), true);
      expect(pastedIds.contains(connection['to']), true);
    }
    editor.undo();
    editor.duplicateScene();
    expect(editor.state.scene.graphics.length, scene.graphics.length);
    final ids = editor.state.scene.graphics.map((g) => g.id).toSet();
    for (final g in editor.state.scene.graphics.where(
      (g) => g.sourceJson.containsKey('FlutterConnection'),
    )) {
      final connection = g.sourceJson['FlutterConnection'] as Map;
      expect(ids.contains(connection['from']), true);
      expect(ids.contains(connection['to']), true);
    }
    await editor.rebuild();
    await editor.close();
    final deleted = scene.copyWith(
      graphics: scene.graphics
          .where((g) => !g.id.endsWith('element-1'))
          .toList(),
    );
    expect(
      deleted.graphics.where(
        (g) => g.sourceJson.containsKey('FlutterConnection'),
      ),
      isEmpty,
    );
  });

  test('planning reuses curated assets without drawing requests and preserves composition during font edits', () async {
    final board = exampleBoard();
    final ai = FakeStudioAi()
      ..answers.add({
        'summary': 'Project dependencies',
        'scenes': [board.toJson()],
      });
    final repo = MemoryStudioRepository()
      ..draft = StudioDocument(
        design: const StudioDesign(style: sketchStudioStyle),
      );
    final art = ArtworkStore();
    final c = StudioCubit(
      repository: repo,
      ai: ai,
      projectId: 'composition',
      size: const Size(960, 540),
      artworks: art,
    );
    addTearDown(() async {
      await c.close();
      await art.dispose();
    });
    await c.load();
    await c.plan('Explain project dependencies', '');
    expect(c.state.document.ready(c.state.scene!), true);
    await c.generateScene();
    expect(ai.prompts.length, 1);
    expect(c.state.scene!.links.length, 4);
    await c.setDesign(
      c.state.document.design.copyWith(
        titleFont: const StudioTextFont(name: 'Noto Sans'),
      ),
    );
    expect(repo.draft!.scenes.single.layout, 'hub');
    expect(repo.draft!.scenes.single.links.length, 4);
    await c.setSceneLayout('process');
    expect(repo.draft!.scenes.single.layout, 'process');
    expect(repo.draft!.scenes.single.links.length, 4);
    expect(ai.prompts.length, 1);
    await c.approveScene();
    expect(
      c
          .approvedScenes()
          .single
          .graphics
          .where((g) => g.sourceJson.containsKey('FlutterConnection'))
          .length,
      4,
    );
  });

  test('reference board uses shared preview/export rendering with sequential connected reveals', () async {
    final art = ArtworkStore();
    addTearDown(art.dispose);
    final board = exampleBoard();
    final doc = StudioDocument(
      scenes: [board],
      assets: {for (final a in studioStarterArt) a.id: a},
    );
    final project = DoodleProject(
      settings: const ProjectSettings(
        hand: 4,
        boardBackground: BoardBackground.solid,
      ),
      scenes: [doc.buildScene(board, const Size(960, 540))],
    );
    final plan = await ProjectPlan.build(project, art);
    final steps = plan.segments.single.plan.graphics;
    for (final step in steps.where(
      (p) => p.graphic.sourceJson.containsKey('FlutterConnection'),
    )) {
      final link = step.graphic.sourceJson['FlutterConnection'] as Map;
      for (final id in [link['from'], link['to']]) {
        final parent = steps.singleWhere((p) => p.graphic.id == id);
        expect(
          step.start,
          greaterThanOrEqualTo(parent.start + parent.duration),
        );
      }
    }
    final recorder = PictureRecorder();
    DoodleRenderer(art).paintProject(
      Canvas(recorder),
      const Size(1600, 900),
      plan,
      plan.duration,
      hideHand: true,
    );
    final picture = recorder.endRecording();
    final image = await picture.toImage(1600, 900);
    final data = await image.toByteData(format: ImageByteFormat.png);
    if (const bool.fromEnvironment('STUDIO_CAPTURE')) {
      await File('/tmp/mbsketch-connected-board.png')
          .writeAsBytes(data!.buffer.asUint8List());
    }
    expect(data!.lengthInBytes, greaterThan(10000));
    final exportRecorder = PictureRecorder();
    DoodleRenderer(art).paintProject(
      Canvas(exportRecorder),
      const Size(1600, 900),
      plan,
      plan.duration,
      exportSample: ExportSample(
        plan.duration,
        sceneIndex: 0,
        sceneTime: plan.duration,
        hideHand: true,
      ),
    );
    final exportPicture = exportRecorder.endRecording();
    final exportImage = await exportPicture.toImage(1600, 900);
    final exportData = await exportImage.toByteData(
      format: ImageByteFormat.png,
    );
    expect(exportData!.buffer.asUint8List(), data.buffer.asUint8List());
    exportImage.dispose();
    exportPicture.dispose();
    image.dispose();
    picture.dispose();
  });
}
