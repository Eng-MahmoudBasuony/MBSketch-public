import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/rendering/artwork.dart';

void main() {
  test('percentage clip and referenced shape retain full stroke length', () {
    for (final body in [
      '<rect x="25%" y="10px" width="50%" height="80%"/>',
      '<use href="#shape" x="25%" y="10px"/>',
    ]) {
      final clips = <ui.Path?>[];
      final result = SvgContours.parse(
        '<svg width="200" height="100"><defs><rect id="shape" width="50%" height="80%"/><clipPath id="c">$body</clipPath></defs><path d="M0 50H200" clip-path="url(#c)"/></svg>',
        onStrokeClips: clips.addAll,
      );
      expect(
        clips.single!.getBounds(),
        const ui.Rect.fromLTWH(50, 10, 100, 80),
      );
      expect(result.$1.single.computeMetrics().single.length, 200);
      expect(result.$2.any((w) => w.contains('not yet supported')), isFalse);
    }
  });
  test(
    'object relative percent clip uses object bounds, not outer viewport',
    () {
      final clips = <ui.Path?>[];
      SvgContours.parse(
        '<svg width="500" height="400"><defs><clipPath id="c" clipPathUnits="objectBoundingBox"><rect x="25%" width="50%" height="100%"/></clipPath></defs><rect x="20" y="30" width="100" height="80" clip-path="url(#c)"/></svg>',
        onStrokeClips: clips.addAll,
      );
      expect(clips.single!.getBounds(), const ui.Rect.fromLTWH(45, 30, 50, 80));
    },
  );
  test('circle percentage radius uses normalized viewport diagonal', () {
    final clips = <ui.Path?>[];
    SvgContours.parse(
      '<svg width="200" height="100"><defs><clipPath id="c"><circle cx="50%" cy="50%" r="25%"/></clipPath></defs><path d="M0 50H100" clip-path="url(#c)"/></svg>',
      onStrokeClips: clips.addAll,
    );
    final bounds = clips.single!.getBounds();
    expect(bounds.center.dx, closeTo(100, .001));
    expect(bounds.center.dy, closeTo(50, .001));
    expect(bounds.width, closeTo(79.0569415, .001));
    expect(bounds.height, closeTo(79.0569415, .001));
  });
}
