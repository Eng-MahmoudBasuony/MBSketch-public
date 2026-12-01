import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/script_studio/application/studio_cubit.dart';
import 'package:mbsketch/features/script_studio/domain/studio_document.dart';

import 'script_studio_test.dart';

import 'package:mbsketch/features/script_studio/application/studio_artwork_validation.dart';
import 'package:mbsketch/l10n/app_strings.dart';

Map<String, dynamic> straightDrawing(String d) => {
  'paths': [
    {'d': d, 'stroke': '#222222', 'fill': 'none', 'width': 2},
  ],
};
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('only the viewport notice is non-blocking; unknown warnings and empty paths remain invalid', () async {
    final store = ArtworkStore();
    final asset = sampleAsset();
    final artwork = await store.load(Graphic(svg: asset.svg));
    addTearDown(store.dispose);
    expect(() => validateStudioArtwork(artwork), returnsNormally);
    final unsafe = Artwork(artwork.picture, artwork.size, artwork.paths, [
      'Stroked path bounds require cap/join validation; viewport bounds retained.',
      'Unknown or unsupported rendering feature',
    ]);
    expect(() => validateStudioArtwork(unsafe), throwsFormatException);
    final empty = Artwork(artwork.picture, artwork.size, [], [
      'Stroked path bounds require cap/join validation; viewport bounds retained.',
    ]);
    expect(() => validateStudioArtwork(empty), throwsFormatException);
  });
  test('horizontal and vertical strokes survive generate, redraw, approve and reuse', () async {
    final repo = MemoryStudioRepository();
    final ai = FakeStudioAi()
      ..answers.addAll([planJson(), straightDrawing('M10 50 H90')]);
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
    await c.plan('Show a code window', '');
    await c.generateScene();
    expect(
      c.state.document.ready(c.state.scene!),
      true,
      reason: c.state.message,
    );
    final horizontal = c.state.document.assetFor(
      c.state.scene!.elements.single,
    )!;
    final loaded = await art.load(Graphic(svg: horizontal.svg));
    expect(loaded.warnings, [
      'Stroked path bounds require cap/join validation; viewport bounds retained.',
    ]);
    expect(loaded.metrics.single.length, closeTo(80, 0.001));
    expect(horizontal.svg, contains('d="M10 50 H90"'));
    final image = await loaded.picture.toImage(100, 100);
    final pixels = (await image.toByteData(format: ImageByteFormat.rawRgba))!
        .buffer
        .asUint8List();
    expect(pixels[(50 * 100 + 50) * 4 + 3], 255);
    expect(pixels[(10 * 100 + 10) * 4 + 3], 0);
    image.dispose();
    await c.approveScene();
    expect(c.approvedScenes().single.graphics.single.svg, horizontal.svg);
    ai.answers.add(straightDrawing('M50 10 V90'));
    await c.redrawElement(0, 'Make the line vertical');
    expect(c.state.document.approved, isEmpty);
    final vertical = c.state.document.assetFor(c.state.scene!.elements.single)!;
    expect(vertical.svg, contains('d="M50 10 V90"'));
    await c.approveScene();
    expect(repo.approved.length, 2);
    expect(repo.approved.first.svg, horizontal.svg);
    final recovered = StudioDocument.fromJson(repo.draft!.toJson());
    expect(recovered.ready(recovered.scenes.single), true);
    final calls = ai.prompts.length;
    await c.generateScene();
    expect(ai.prompts.length, calls);
    final before = c.state.document;
    ai.answers.add(straightDrawing('M10 10 L900 900'));
    await c.redrawElement(0, 'Invalid outside shape');
    expect(c.state.document, same(before));
    expect(
      c.state.message,
      'Drawing rejected: a path is empty or outside the drawing area. Saved drawings are unchanged.',
    );
    expect(arabicStrings[c.state.message], isNotNull);
  });
}
