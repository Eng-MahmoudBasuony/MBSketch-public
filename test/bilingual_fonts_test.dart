import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/text/language_fonts.dart';
import 'package:mbsketch/features/script_studio/domain/sessions/studio_cubit.dart';
import 'package:mbsketch/features/script_studio/domain/studio_document.dart';

import 'package:mbsketch/features/text_editing/domain/use_cases/resolve_font_variants.dart';

import 'script_studio_test.dart';

Future<TextFontFace> face(String name) async {
  final data = await rootBundle.load('assets/fonts/$name.ttf');
  return TextFontFace(
    name: name,
    data: base64Encode(data.buffer.asUint8List()),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'bold faces follow each script and survive a project round trip',
    () async {
      final arabic = await face('Tajawal-Bold');
      final english = await face('Inter-Bold');
      final resolver = ResolveFontVariants((_) async* {
        yield Uint8List(3);
        yield base64Decode(arabic.data);
        yield base64Decode((await face('Inter-SemiBold')).data);
        yield base64Decode(english.data);
      });
      final original = Graphic(
        text: 'بيت Flutter',
        bold: true,
        languageFonts: TextLanguageFonts(
          enabled: true,
          arabic: await face('Tajawal-Regular'),
          english: await face('Inter-Regular'),
        ),
      );
      final resolved = await resolver(original);
      final loaded = Graphic.fromJson(
        jsonDecode(jsonEncode(resolved.toJson())),
      );
      final faces = loaded.fontVariants.faces;
      expect(faces['ar-b']?.data == arabic.data, isTrue);
      expect(faces['en-b']?.data == english.data, isTrue);
      expect(loaded.copyWith(clearFontData: true).fontVariants.faces, isEmpty);
      final store = ArtworkStore();
      addTearDown(store.dispose);
      final before = await store.load(original);
      final after = await store.load(loaded);
      expect(after.warnings, isEmpty);
      expect(identical(before, after), isFalse);
    },
  );

  test('missing bold never substitutes a different family', () async {
    final original = Graphic(
      text: 'Flutter',
      bold: true,
      fontData: (await face('Inter-Regular')).data,
    );
    final resolver = ResolveFontVariants((_) async* {
      yield base64Decode((await face('Tajawal-Bold')).data);
    });
    expect(await resolver(original), same(original));
  });

  test('language classification preserves Arabic marks, Latin digits and emoji pairs', () {
    expect(arabicFontPositions('حُزم'), [true, true, true, true]);
    expect(arabicFontPositions('Pub 12'), everyElement(false));
    expect(arabicFontPositions('(حزم) Pub'), [
      true,
      true,
      true,
      true,
      true,
      true,
      false,
      false,
      false,
    ]);
    expect(arabicFontPositions('😀حزم').take(2), [true, true]);
    expect(arabicFontPositions('حزم\n Pub').skip(4), everyElement(false));
  });

  test('mixed text outlines use both selected faces and persist through project serialization', () async {
    final arabic = await face('Tajawal-Regular');
    final english = await face('NotoSans-Bold');
    final pair = TextLanguageFonts(
      enabled: true,
      arabic: arabic,
      english: english,
    );
    final art = ArtworkStore();
    addTearDown(art.dispose);
    final mixed = Graphic(text: 'حزم Packages', languageFonts: pair);
    final loaded = Graphic.fromJson(jsonDecode(jsonEncode(mixed.toJson())));
    expect(loaded.text, mixed.text);
    expect(loaded.languageFonts.toJson(), pair.toJson());
    final actual = await art.load(loaded);
    final ar = await art.load(Graphic(text: 'حزم', fontData: arabic.data));
    // Explicitly enter the same shaping engine for the reference Latin face.
    final en = await art.load(
      Graphic(
        text: 'Packages',
        font: 'Noto Sans Arabic',
        fontData: english.data,
      ),
    );
    expect(actual.warnings, isEmpty);
    expect(actual.metrics.length, ar.metrics.length + en.metrics.length);
    expect(actual.length, closeTo(ar.length + en.length, .01));
    final differentEnglish = pair.copyWith(
      english: await face('NotoSans-Regular'),
    );
    final changed = await art.load(
      mixed.copyWith(languageFonts: differentEnglish),
    );
    expect(changed.length, isNot(closeTo(actual.length, .01)));
    final sameArabic = await art.load(
      Graphic(text: 'حزم', languageFonts: differentEnglish),
    );
    expect(sameArabic.length, closeTo(ar.length, .01));
    final onlyEnglish = await art.load(
      Graphic(text: 'Packages', languageFonts: pair),
    );
    expect(onlyEnglish.length, closeTo(en.length, .01));
    final edited = loaded.copyWith(text: 'حزم Packages 2', x: 40);
    expect(edited.languageFonts.toJson(), pair.toJson());
    final unified = loaded.copyWith(languageFonts: const TextLanguageFonts());
    expect(Graphic.fromJson(unified.toJson()).languageFonts.enabled, false);
    final legacy = Graphic.fromJson({'RawText': 'Legacy'});
    expect(legacy.languageFonts.enabled, false);
  });

  test('studio remembers shared and split choices independently with no AI requests', () async {
    final scene = StudioScene(
      title: 'Title',
      narration: 'Narration',
      visual: 'Text',
      elements: [
        StudioElement.fromJson({
          ...elementJson(),
          'kind': 'text',
          'text': 'حزم Packages',
          'textRole': 'title',
        }),
        StudioElement.fromJson({
          ...elementJson(),
          'kind': 'text',
          'text': 'نص Body',
          'textRole': 'body',
        }),
      ],
    );
    const oldDesign = StudioDesign(
      titleFont: StudioTextFont(name: 'Noto Sans Arabic'),
    );
    final repo = MemoryStudioRepository()
      ..draft = StudioDocument(
        design: oldDesign,
        scenes: [scene],
        approved: {scene.id},
      );
    final ai = FakeStudioAi();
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
    final pair = TextLanguageFonts(
      enabled: true,
      arabic: await face('Tajawal-Regular'),
      english: await face('NotoSans-Bold'),
    );
    await c.setDesign(oldDesign.copyWith(titleLanguages: pair));
    expect(c.state.document.approved, isEmpty);
    expect(c.state.scene!.id, isNot(scene.id));
    final doc = StudioDocument.fromJson(repo.draft!.toJson());
    final graphics = doc
        .buildScene(doc.scenes.single, const Size(960, 540))
        .graphics;
    expect(graphics.first.languageFonts.toJson(), pair.toJson());
    expect(graphics.last.languageFonts.enabled, false);
    await c.setDesign(
      doc.design.copyWith(titleLanguages: pair.copyWith(enabled: false)),
    );
    expect(c.state.document.design.titleFont.name, oldDesign.titleFont.name);
    expect(
      c.state.document.design.titleLanguages.english.data,
      pair.english.data,
    );
    await c.setDesign(c.state.document.design.copyWith(titleLanguages: pair));
    expect(ai.prompts, isEmpty);
    expect(repo.draft!.design.titleLanguages.toJson(), pair.toJson());
  });
}
