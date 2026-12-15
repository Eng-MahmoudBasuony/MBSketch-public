import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';

Future<void> ready(EditorCubit e) async {
  if (e.state.busy || e.state.plan == null) {
    await e.stream
        .firstWhere((s) => !s.busy && s.plan != null)
        .timeout(const Duration(seconds: 30));
  }
  expect(e.state.error, isNull);
}

Future<String> embedded(String name) async => base64Encode(
  (await rootBundle.load('assets/fonts/$name.ttf')).buffer.asUint8List(),
);
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'all existing text identity fields distinguish cached artwork',
    () async {
      final store = ArtworkStore();
      try {
        final base = Graphic(text: 'Cache QA', fontSize: 30);
        final first = await store.load(base);
        expect(await store.load(Graphic.fromJson(base.toJson())), same(first));
        expect(
          await store.load(
            base.copyWith(
              id: 'other',
              name: 'Other',
              x: 99,
              y: 42,
              width: 400,
              height: 300,
              rotation: 90,
              delay: 5,
              duration: 8,
              locked: true,
              visible: false,
              groupId: 'group',
            ),
          ),
          same(first),
        );
        final cases = <String, Graphic>{
          'text': base.copyWith(text: 'Different'),
          'font name': base.copyWith(font: 'Other'),
          'font size': base.copyWith(fontSize: 31),
          'bold': base.copyWith(bold: true),
          'italic': base.copyWith(italic: true),
          'underline': base.copyWith(underline: true),
          'strike': base.copyWith(strike: true),
          'color': base.copyWith(color: 0xff123456),
          'font data': base.copyWith(fontData: await embedded('NotoSans-Bold')),
          'language enabled': base.copyWith(
            languageFonts: const TextLanguageFonts(enabled: true),
          ),
          'unused Arabic name': base.copyWith(
            languageFonts: const TextLanguageFonts(
              arabic: TextFontFace(name: 'Other'),
            ),
          ),
          'unused English name': base.copyWith(
            languageFonts: const TextLanguageFonts(
              english: TextFontFace(name: 'Other'),
            ),
          ),
          'unused Arabic data': base.copyWith(
            languageFonts: TextLanguageFonts(
              arabic: TextFontFace(
                name: 'Noto',
                data: await embedded('NotoSansArabic'),
              ),
            ),
          ),
          'unused English data': base.copyWith(
            languageFonts: TextLanguageFonts(
              english: TextFontFace(
                name: 'Noto',
                data: await embedded('NotoSans-Regular'),
              ),
            ),
          ),
          for (final run in [
            const TextFormatRun(start: 0, length: 2),
            const TextFormatRun(start: 1, length: 2),
            const TextFormatRun(start: 0, length: 3),
            const TextFormatRun(start: 0, length: 2, bold: true),
            const TextFormatRun(start: 0, length: 2, italic: true),
            const TextFormatRun(start: 0, length: 2, underline: true),
            const TextFormatRun(start: 0, length: 2, strike: true),
          ])
            'run ${jsonEncode(run.toJson())}': base.copyWith(formatRuns: [run]),
          'run order A': base.copyWith(
            formatRuns: const [
              TextFormatRun(start: 0, length: 2, bold: true),
              TextFormatRun(start: 0, length: 2),
            ],
          ),
          'run order B': base.copyWith(
            formatRuns: const [
              TextFormatRun(start: 0, length: 2),
              TextFormatRun(start: 0, length: 2, bold: true),
            ],
          ),
        };
        final seen = <Artwork>{first};
        for (final entry in cases.entries) {
          final art = await store.load(entry.value);
          expect(seen.contains(art), false, reason: entry.key);
          seen.add(art);
          expect(
            await store.load(
              Graphic.fromJson({
                ...entry.value.toJson(),
                'FlutterLanguageFonts': entry.value.languageFonts.toJson(),
              }),
            ),
            same(art),
            reason: entry.key,
          );
        }
      } finally {
        await store.dispose();
      }
    },
  );
  test('legacy prefix and numeric identity policy stays unchanged', () async {
    final store = ArtworkStore();
    try {
      // Preserve existing serialized-prefix equivalence; this is not a text-policy repair.
      final a = Graphic(text: 'A:B', font: 'C');
      final b = Graphic(text: 'A', font: 'B:C');
      expect(store.key(a), store.key(b));
      expect(await store.load(a), same(await store.load(b)));
      final empty = Graphic();
      final literal = Graphic(text: 'null');
      expect(store.key(empty), store.key(literal));
      expect(await store.load(empty), same(await store.load(literal)));
      expect(
        store.key(Graphic(text: 'x', fontSize: -0.0)),
        isNot(store.key(Graphic(text: 'x', fontSize: 0.0))),
      );
    } finally {
      await store.dispose();
    }
  });
  test(
    'text undo redo clipboard and pending supersession preserve cached content',
    () async {
      final store = ArtworkStore();
      final editor = EditorCubit(store);
      try {
        final g = Graphic(id: 'text', text: 'Hello العربية', fontSize: 28);
        final old = DoodleProject(
          id: 'old',
          scenes: [
            Scene(graphics: [g]),
          ],
        );
        editor.load(old);
        await ready(editor);
        final original =
            editor.state.plan!.segments.single.plan.graphics.single.artwork;
        editor.select(g.id);
        editor.copy();
        editor.updateGraphic(g.copyWith(text: 'Changed العربية'));
        await ready(editor);
        expect(
          editor.state.plan!.segments.single.plan.graphics.single.artwork,
          isNot(same(original)),
        );
        editor.undo();
        await ready(editor);
        expect(
          editor.state.plan!.segments.single.plan.graphics.single.artwork,
          same(original),
        );
        editor.redo();
        await ready(editor);
        editor.load(DoodleProject(id: 'new'));
        await ready(editor);
        editor.paste();
        await ready(editor);
        expect(
          editor.state.plan!.segments.single.plan.graphics.single.artwork,
          same(original),
        );
        // Build legitimately crosses a shaping await; a later load wins.
        editor.load(old);
        editor.load(DoodleProject(id: 'latest'));
        await ready(editor);
        await Future<void>.delayed(const Duration(milliseconds: 30));
        expect(editor.state.plan!.project.id, 'latest');
        expect(await store.load(g), same(original));
      } finally {
        await editor.close();
        await store.dispose();
      }
    },
  );
  test(
    'English Arabic rich-run geometry preview and export characterization',
    () async {
      final store = ArtworkStore();
      final output = <String, Object?>{};
      try {
        final arabic = await embedded('NotoSansArabic');
        final english = await embedded('NotoSans-Regular');
        for (final (name, g) in [
          ('english', Graphic(text: 'Hello cache 123', fontData: english)),
          (
            'arabic',
            Graphic(
              text: 'السَّلَامُ عَلَيْكُمْ',
              font: 'Noto Sans Arabic',
              fontData: arabic,
            ),
          ),
          (
            'mixed',
            Graphic(
              text: 'حزم Packages 123',
              languageFonts: TextLanguageFonts(
                enabled: true,
                arabic: TextFontFace(name: 'Noto Arabic', data: arabic),
                english: TextFontFace(name: 'Noto', data: english),
              ),
              formatRuns: const [
                TextFormatRun(start: 0, length: 3, bold: true, underline: true),
                TextFormatRun(start: 4, length: 8, italic: true),
              ],
            ),
          ),
        ]) {
          final art = await store.load(g);
          final plan = await ProjectPlan.build(
            DoodleProject(
              scenes: [
                Scene(graphics: [g]),
              ],
            ),
            store,
          );
          final pictures = <String>[];
          for (final time in [plan.duration * .4, plan.duration]) {
            for (final preview in [true, false]) {
              final recorder = ui.PictureRecorder();
              DoodleRenderer(store).paintProject(
                ui.Canvas(recorder),
                const ui.Size(480, 270),
                plan,
                time,
                hideHand: true,
                usePreviewCache: preview,
              );
              final picture = recorder.endRecording();
              final image = await picture.toImage(480, 270);
              try {
                pictures.add(
                  sha256
                      .convert((await image.toByteData())!.buffer.asUint8List())
                      .toString(),
                );
              } finally {
                image.dispose();
                picture.dispose();
              }
            }
          }
          expect(pictures[0], pictures[1]);
          expect(pictures[2], pictures[3]);
          output[name] = {
            'width': art.size.width,
            'height': art.size.height,
            'lengths': art.strokeLengths,
            'pathBounds': art.paths
                .map((p) => p.getBounds().toString())
                .toList(),
            'pixels': pictures,
          };
        }
        final directory =
            Platform.environment['TEXT_CACHE_CHARACTERIZATION_DIR'];
        if (directory != null) {
          await Directory(directory).create(recursive: true);
          await File('$directory/render.json')
              .writeAsString(jsonEncode(output));
        }
      } finally {
        await store.dispose();
      }
    },
  );
}
