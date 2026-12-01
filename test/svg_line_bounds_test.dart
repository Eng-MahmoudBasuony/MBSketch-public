import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math_64.dart';
import 'package:mbsketch/core/rendering/svg_line_bounds.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/image_elements/presentation/image_editor/svg_import_notice.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('line caps have exact bounds under affine scale', () {
    final matrix = Matrix4.diagonal3Values(2, 3, 1);
    for (final cap in ['butt', 'round', 'square']) {
      expect(
        svgLineBounds(
          const ui.Offset(10, 20),
          const ui.Offset(30, 20),
          4,
          cap,
          matrix,
        ),
        cap == 'butt'
            ? const ui.Rect.fromLTRB(20, 54, 60, 66)
            : const ui.Rect.fromLTRB(16, 54, 64, 66),
      );
    }
    expect(
      svgLineBounds(
        ui.Offset.zero,
        const ui.Offset(10, 10),
        2,
        'square',
        Matrix4.identity(),
      )!.left,
      closeTo(-1.41421356237, 1e-9),
    );
  });
  test('tight line image and animated path share the painted origin', () async {
    final store = ArtworkStore();
    addTearDown(store.dispose);
    final art = await store.load(
      Graphic(
        svg: '<svg width="100" height="100"><line x1="20" y1="30" x2="60" y2="30" stroke="black" stroke-width="10" stroke-linecap="round"/></svg>',
      ),
    );
    expect(art.warnings, isEmpty);
    expect(art.size, const ui.Size(50, 10));
    expect(art.paths.single.getBounds(), const ui.Rect.fromLTRB(5, 5, 45, 5));
    final image = await art.picture.toImage(50, 10);
    final bytes = (await image.toByteData())!;
    expect(bytes.getUint8((5 * 50 + 25) * 4 + 3), 255);
    image.dispose();
  });
  test(
    'import notices group bounds diagnostics and preserve effect warnings',
    () {
      expect(svgImportNotice([]), isNull);
      expect(
        svgImportNotice([
          'Stroked path bounds require cap/join validation; viewport bounds retained.',
        ]),
        'SVG imported with its original margins to protect stroke edges.',
      );
      expect(
        svgImportNotice(['unsupported mask']),
        contains('Preview the animation'),
      );
    },
  );
}
