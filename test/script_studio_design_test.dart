import 'dart:convert';
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/script_studio/domain/sessions/studio_cubit.dart';
import 'package:mbsketch/features/script_studio/domain/studio_document.dart';
import 'package:mbsketch/features/script_studio/domain/studio_schema.dart';

import 'script_studio_test.dart';

StudioElement titleElement() => StudioElement.fromJson({
  ...elementJson(),
  'kind': 'text',
  'text': 'Packages',
  'textRole': 'title',
  'textColor': '#C43C3C',
});
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('legacy drafts retain automatic fonts, black text and classic asset identities', () {
    final asset = sampleAsset();
    final raw = StudioDocument(
      scenes: [
        StudioScene(
          title: 'Old',
          narration: 'Original',
          visual: 'Window',
          elements: [titleElement(), asset.element.withAsset(asset.id)],
        ),
      ],
      assets: {asset.id: asset},
    ).toJson();
    raw.remove('design');
    raw.remove('plannedStyle');
    final elements =
        ((raw['scenes'] as List).single as Map)['elements'] as List;
    (elements.first as Map).remove('textRole');
    (elements.first as Map).remove('textColor');
    final doc = StudioDocument.fromJson(raw);
    expect(doc.design.titleFont.automatic, true);
    expect(doc.scenes.single.elements.first.textRole, 'title');
    final scene = doc.buildScene(doc.scenes.single, const Size(960, 540));
    expect(scene.graphics.first.font, 'Noto Sans');
    expect(scene.graphics.first.color, 0xff000000);
    expect(scene.graphics.last.svg, asset.svg);
    expect(StudioAsset.fromJson(asset.toJson()).id, asset.id);
  });
  test('font changes embed local faces, touch only text, preserve drawings and use no AI calls', () async {
    final bytes = await rootBundle.load('assets/fonts/NotoSans-Bold.ttf');
    final embedded = base64Encode(
      bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
    );
    final asset = sampleAsset();
    final scene = StudioScene(
      title: 'Packages',
      narration: 'Original',
      visual: 'Window',
      elements: [
        titleElement(),
        StudioElement.fromJson({
          ...elementJson(),
          'kind': 'text',
          'text': 'نص عربي',
          'textRole': 'body',
          'y': .7,
          'height': .1,
        }),
        asset.element.withAsset(asset.id),
      ],
    );
    final repo = MemoryStudioRepository()
      ..draft = StudioDocument(
        scenes: [scene],
        assets: {asset.id: asset},
        approved: {scene.id},
      );
    final art = ArtworkStore();
    final ai = FakeStudioAi();
    final c = StudioCubit(
      repository: repo,
      ai: ai,
      projectId: 'p',
      size: const Size(960, 540),
      artworks: art,
    );
    addTearDown(() async {
      await c.close();
      await art.dispose();
    });
    await c.load();
    final original = c.approvedScenes().single;
    await c.setDesign(
      StudioDesign(
        titleFont: StudioTextFont(name: 'Chosen Bold', data: embedded),
        bodyFont: const StudioTextFont(name: 'Noto Sans Arabic'),
      ),
    );
    expect(ai.prompts, isEmpty);
    expect(c.state.document.approved, isEmpty);
    expect(c.state.scene!.id, isNot(scene.id));
    final restored = StudioDocument.fromJson(
      jsonDecode(jsonEncode(repo.draft!.toJson())) as Map<String, dynamic>,
    );
    final graphics = restored
        .buildScene(restored.scenes.single, const Size(960, 540))
        .graphics;
    expect(graphics.first.fontData, embedded);
    expect(graphics.first.font, 'Chosen Bold');
    expect(graphics.first.color, 0xffc43c3c);
    expect(graphics[1].font, 'Noto Sans Arabic');
    expect(graphics.last.fontData, isNull);
    expect(graphics.last.svg, asset.svg);
    expect(original.graphics.first.fontData, isNull);
    await c.approveScene();
    final exported = Scene.fromJson(c.approvedScenes().single.toJson());
    expect(exported.graphics.first.fontData, embedded);
    expect(exported.graphics.last.svg, asset.svg);
  });
  test('styles have distinct asset identities and style changes invalidate only plan cache', () async {
    final classic = sampleAsset();
    final colored = StudioAsset.fromDrawing(
      classic.element,
      drawingJson(),
      style: sketchStudioStyle,
    );
    expect(colored.id, isNot(classic.id));
    expect(StudioAsset.fromJson(colored.toJson()).style, sketchStudioStyle);
    expect(
      searchAssets([classic, colored], '', style: sketchStudioStyle).single.id,
      colored.id,
    );
    final repo = MemoryStudioRepository()..approved = [classic];
    final ai = FakeStudioAi()..answers.add(planJson());
    final art = ArtworkStore();
    final c = StudioCubit(
      repository: repo,
      ai: ai,
      projectId: 'p',
      size: const Size(960, 540),
      artworks: art,
    );
    addTearDown(() async {
      await c.close();
      await art.dispose();
    });
    await c.load();
    await c.plan('Packages', '');
    expect(c.state.document.ready(c.state.scene!), true);
    final old = c.state.document;
    await c.setDesign(const StudioDesign(style: sketchStudioStyle));
    expect(c.state.document.drawingStyle, classicStudioStyle);
    expect(c.state.document.scenes, old.scenes);
    expect(ai.prompts.length, 1);
    ai.answers.add(planJson());
    await c.plan('Packages', '');
    expect(ai.prompts.length, 2);
    final offered = (jsonDecode(ai.prompts.last) as Map)['library'] as List;
    expect(offered, isNotEmpty);
    expect(
      offered.every(
        (a) => a['style'] == sketchStudioStyle && a['id'] != classic.id,
      ),
      true,
    );
    expect(c.state.document.ready(c.state.scene!), false);
    ai.answers.add(drawingJson());
    await c.generateScene();
    expect(c.state.document.assets.values.single.style, sketchStudioStyle);
    expect(ai.prompts.last, contains(sketchStudioStyle));
    expect(ai.prompts.join(), isNot(contains('fontData')));
    await c.approveScene();
    expect(repo.approved.map((a) => a.style).toSet(), {
      classicStudioStyle,
      sketchStudioStyle,
    });
  });
  test(
    'colored vector fills render and remain independent of editable text',
    () async {
      final art = ArtworkStore();
      addTearDown(art.dispose);
      final asset = StudioAsset.fromDrawing(sampleAsset().element, {
        'paths': [
          {
            'd': 'M10 10 H90 V90 H10 Z',
            'stroke': '#222222',
            'fill': '#E2EEDB',
            'width': 2,
          },
        ],
      }, style: sketchStudioStyle);
      final rendered = await art.load(Graphic(svg: asset.svg));
      final image = await rendered.picture.toImage(
        rendered.size.width.ceil(),
        rendered.size.height.ceil(),
      );
      final bytes = (await image.toByteData(format: ImageByteFormat.rawRgba))!
          .buffer
          .asUint8List();
      final center = ((image.height ~/ 2) * image.width + image.width ~/ 2) * 4;
      expect(bytes.sublist(center, center + 4), [226, 238, 219, 255]);
      image.dispose();
      expect(
        studioPlanningInstructions(sketchStudioStyle),
        contains('Do not invent facts'),
      );
      expect(
        studioIllustrationInstructions(sketchStudioStyle),
        contains('no text, letters, code'),
      );
    },
  );
}
