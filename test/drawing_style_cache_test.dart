import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/drawing/domain/drawing_geometry.dart';

void main() {
  const editable =
      '<svg data-mbsketch-reveal="centerline">'
      '<path d="M0 0L10 10" stroke="#1565c0" stroke-width="4"/></svg>';

  test(
    'immutable drawing eligibility reuses style and invalidates on edits',
    () {
      final graphic = Graphic(svg: editable);
      final original = DrawingGeometry.styleOf(graphic)!;
      expect(DrawingGeometry.styleOf(graphic), same(original));
      expect(DrawingGeometry.canEditStyle(graphic), isTrue);
      expect(original.color, 0xff1565c0);
      expect(original.width, 4);
      final changed = DrawingGeometry.withWidth(graphic, 10);
      expect(DrawingGeometry.styleOf(changed)!.width, 10);
      expect(DrawingGeometry.styleOf(graphic), same(original));
      final recolored = DrawingGeometry.withColor(graphic, 0xff8647c9);
      expect(DrawingGeometry.styleOf(recolored)!.color, 0xff8647c9);
      expect(DrawingGeometry.styleOf(graphic.copyWith(locked: true)), isNull);
      expect(DrawingGeometry.styleOf(graphic.copyWith(visible: false)), isNull);
      expect(DrawingGeometry.styleOf(graphic.copyWith(svg: '<svg/>')), isNull);
      expect(
        DrawingGeometry.styleOf(Graphic.fromJson(graphic.toJson()))!.width,
        4,
      );
    },
  );

  test('style eligibility preserves conservative imported-artwork guards', () {
    for (final source in [
      '<svg><path d="M0 0L10 10" stroke="#1565c0" stroke-width="4"/></svg>',
      editable.replaceFirst('width="4"', 'width="99"'),
      editable.replaceFirst('</svg>', '<path d="M2 2L3 3"/></svg>'),
      editable.replaceFirst('stroke="#1565c0"', 'stroke="red"'),
    ]) {
      final graphic = Graphic(svg: source);
      expect(DrawingGeometry.styleOf(graphic), isNull);
      expect(DrawingGeometry.styleOf(graphic), isNull);
      expect(DrawingGeometry.withWidth(graphic, 8), same(graphic));
    }
  });

  test('literal eligibility marker remains valid beyond the SVG root header', () {
    for (final source in [
      editable
          .replaceFirst('data-mbsketch-reveal="centerline"', '')
          .replaceFirst(
            '</svg>',
            '<!--data-mbsketch-reveal="centerline"--></svg>',
          ),
      '<svg><g data-mbsketch-reveal="centerline">'
          '<path d="M0 0L10 10" stroke="#1565c0" stroke-width="4"/></g></svg>',
    ]) {
      final graphic = Graphic(svg: source);
      expect(DrawingGeometry.styleOf(graphic)!.width, 4);
      expect(
        DrawingGeometry.styleOf(DrawingGeometry.withWidth(graphic, 8))!.width,
        8,
      );
    }
  });
}
