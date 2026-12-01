import 'dart:typed_data';
import 'dart:ui';

/// Recover enclosed white surfaces and conservatively supported frame interiors.
/// A single containing automatic part owns each surface. Manual cutouts and
/// exterior paper are never extended beyond a supported containing frame. Foreground pixels remain independently
/// owned; this is an underpainting, not a second copy of the lettering.
Map<String, Object> referenceSurfaces(Map<String, Object> input) {
  final pixels = input['pixels'] as Uint8List;
  final width = input['width'] as int, height = input['height'] as int;
  final crops = input['crops'] as List<Rect>;
  final automatic = input['automatic'] as List<bool>;
  final ids = input['ids'] as List<String>;
  final owners = Int16List(width * height)..fillRange(0, width * height, -1);
  final colors = Uint8List(pixels.length);
  final replace = Uint8List(width * height);
  final seen = Uint8List(width * height);
  final queue = Int32List(width * height);
  bool white(int n) {
    final i = n * 4;
    return pixels[i + 3] == 255 &&
        pixels[i] >= 238 &&
        pixels[i + 1] >= 238 &&
        pixels[i + 2] >= 238;
  }

  for (var start = 0; start < seen.length; start++) {
    if (seen[start] != 0 || !white(start)) continue;
    var head = 0, tail = 1;
    queue[0] = start;
    seen[start] = 1;
    var left = start % width, right = left;
    var top = start ~/ width, bottom = top;
    final sums = [0, 0, 0];
    var exterior = false;
    while (head < tail) {
      final n = queue[head++], x = n % width, y = n ~/ width;
      if (x < left) left = x;
      if (x > right) right = x;
      if (y < top) top = y;
      if (y > bottom) bottom = y;
      for (var c = 0; c < 3; c++) {
        sums[c] += pixels[n * 4 + c];
      }
      if (x == 0 || y == 0 || x == width - 1 || y == height - 1) {
        exterior = true;
      }
      for (final next in [
        if (x > 0) n - 1,
        if (x + 1 < width) n + 1,
        if (y > 0) n - width,
        if (y + 1 < height) n + width,
      ]) {
        if (pixels[next * 4 + 3] == 0) exterior = true;
        if (seen[next] != 0 || !white(next)) continue;
        seen[next] = 1;
        queue[tail++] = next;
      }
    }
    if (exterior || tail < 64) continue;
    final bounds = Rect.fromLTRB(
      left / width,
      top / height,
      (right + 1) / width,
      (bottom + 1) / height,
    );
    final candidates =
        [
          for (var i = 0; i < crops.length; i++)
            if (automatic[i] &&
                crops[i].inflate(1 / width).contains(bounds.topLeft) &&
                crops[i].inflate(1 / width).contains(bounds.bottomRight))
              i,
        ]..sort((a, b) {
          final area = (crops[a].width * crops[a].height).compareTo(
            crops[b].width * crops[b].height,
          );
          return area == 0 ? ids[a].compareTo(ids[b]) : area;
        });
    if (candidates.isEmpty) continue;
    final label = candidates.first;
    final bw = right - left + 3, bh = bottom - top + 3;
    final barrier = Uint8List(bw * bh);
    for (var i = 0; i < tail; i++) {
      final n = queue[i];
      barrier[(n ~/ width - top + 1) * bw + n % width - left + 1] = 1;
    }
    // Flood outside this connected surface. Remaining holes are its internal
    // letters/icons and receive only a neutral underpainting beneath the ink.
    final outside = Uint8List(barrier.length);
    final flood = Int32List(barrier.length);
    head = 0;
    var end = 1;
    outside[0] = 1;
    while (head < end) {
      final n = flood[head++], x = n % bw, y = n ~/ bw;
      for (final next in [
        if (x > 0) n - 1,
        if (x + 1 < bw) n + 1,
        if (y > 0) n - bw,
        if (y + 1 < bh) n + bw,
      ]) {
        if (barrier[next] != 0 || outside[next] != 0) continue;
        outside[next] = 1;
        flood[end++] = next;
      }
    }
    for (var y = top; y <= bottom; y++) {
      for (var x = left; x <= right; x++) {
        if (outside[(y - top + 1) * bw + x - left + 1] != 0) continue;
        final n = y * width + x;
        if (owners[n] >= 0) continue;
        owners[n] = label;
        for (var c = 0; c < 3; c++) {
          colors[n * 4 + c] = white(n)
              ? pixels[n * 4 + c]
              : (sums[c] / tail).round();
        }
        colors[n * 4 + 3] = 255;
      }
    }
  }
  final originalOwners = input['owners'] as Int16List?;
  final resolved = originalOwners == null
      ? null
      : Int16List.fromList(originalOwners);
  if (resolved != null) {
    // A containing frame can have a deliberate opening (for an arrow), or a
    // translucent textured interior. Closed-white flood filling cannot cover
    // those cases. Require multiple contained parts and ink on three sides.
    final parents = <int>[];
    for (var label = 0; label < crops.length; label++) {
      final crop = crops[label];
      if (!automatic[label] || crop.width * crop.height < .04) continue;
      final children = crops
          .where(
            (r) =>
                r != crop &&
                crop.contains(r.topLeft) &&
                crop.contains(r.bottomRight),
          )
          .length;
      if (children < 1) continue;
      final sides = <int>{};
      for (var n = 0; n < resolved.length; n++) {
        if (originalOwners![n] != label || pixels[n * 4 + 3] < 128) continue;
        final low = [
          pixels[n * 4],
          pixels[n * 4 + 1],
          pixels[n * 4 + 2],
        ].reduce((a, b) => a < b ? a : b);
        if (low > 160) continue;
        final x = (n % width + .5) / width, y = (n ~/ width + .5) / height;
        if ((x - crop.left).abs() < crop.width * .08) sides.add(0);
        if ((x - crop.right).abs() < crop.width * .08) sides.add(1);
        if ((y - crop.top).abs() < crop.height * .08) sides.add(2);
        if ((y - crop.bottom).abs() < crop.height * .08) sides.add(3);
      }
      if (sides.length >= 3) parents.add(label);
    }
    parents.sort(
      (a, b) => (crops[a].width * crops[a].height).compareTo(
        crops[b].width * crops[b].height,
      ),
    );
    for (var n = 0; n < resolved.length; n++) {
      final point = Offset(
        (n % width + .5) / width,
        (n ~/ width + .5) / height,
      );
      final parent = parents.where((i) => crops[i].contains(point)).firstOrNull;
      if (parent == null) continue;
      final i = n * 4, alpha = pixels[i + 3];
      final low = [
        pixels[i],
        pixels[i + 1],
        pixels[i + 2],
      ].reduce((a, b) => a < b ? a : b);
      final high = [
        pixels[i],
        pixels[i + 1],
        pixels[i + 2],
      ].reduce((a, b) => a > b ? a : b);
      // Preserve actual translucent neutral texture once, on the frame.
      if (alpha > 0 &&
          high - low <= 12 &&
          (low * alpha / 255 + 255 - alpha) >= 210) {
        // A foreground crop may cross the containing frame's boundary. Its
        // pale lettering and white cards are owned content, not frame texture.
        // Supported underpainting is reconstructed separately below; copying
        // these source pixels here would reveal a ghost of the child early.
        if (resolved[n] >= 0 && resolved[n] != parent) continue;
        if (resolved[n] < 0 || resolved[n] == parent) resolved[n] = parent;
        owners[n] = parent;
        for (var c = 0; c < 3; c++) {
          colors[i + c] = (pixels[i + c] * alpha / 255).round();
        }
        colors[i + 3] = alpha;
      }
    }
    for (final parent in parents) {
      final childMask = Uint8List(resolved.length);
      for (final entry in crops.indexed) {
        final r = entry.$2;
        if (entry.$1 == parent ||
            !crops[parent].contains(r.topLeft) ||
            !crops[parent].contains(r.bottomRight)) {
          continue;
        }
        final left = (r.left * width).floor().clamp(0, width),
            right = (r.right * width).ceil().clamp(0, width);
        final top = (r.top * height).floor().clamp(0, height),
            bottom = (r.bottom * height).ceil().clamp(0, height);
        for (var y = top; y < bottom; y++) {
          childMask.fillRange(y * width + left, y * width + right, 1);
        }
      }
      final nearest = Int32List(resolved.length)
        ..fillRange(0, resolved.length, -1);
      var head = 0, tail = 0;
      for (var n = 0; n < resolved.length; n++) {
        // Coloured containers need their own surface too. Never seed from
        // lettering, outlines, or pixels in a child crop: those would reproduce
        // fragments of future artwork in the parent's reconstructed fill.
        final i = n * 4, a = pixels[i + 3];
        final light =
            .2126 * pixels[i] + .7152 * pixels[i + 1] + .0722 * pixels[i + 2];
        if (resolved[n] == parent &&
            childMask[n] == 0 &&
            a > 0 &&
            light >= 40 &&
            crops[parent].contains(
              Offset((n % width + .5) / width, (n ~/ width + .5) / height),
            )) {
          owners[n] = parent;
          for (var c = 0; c < 3; c++) {
            colors[i + c] = (pixels[i + c] * a / 255).round();
          }
          colors[i + 3] = a;
        }
        if (owners[n] == parent && resolved[n] == parent && childMask[n] == 0) {
          nearest[n] = n;
          queue[tail++] = n;
        }
      }
      while (head < tail) {
        final n = queue[head++], x = n % width, y = n ~/ width;
        for (final next in [
          if (x > 0) n - 1,
          if (x + 1 < width) n + 1,
          if (y > 0) n - width,
          if (y + 1 < height) n + width,
        ]) {
          if (nearest[next] >= 0 ||
              !crops[parent].contains(
                Offset(
                  (next % width + .5) / width,
                  (next ~/ width + .5) / height,
                ),
              )) {
            continue;
          }
          nearest[next] = nearest[n];
          queue[tail++] = next;
        }
      }
      for (var n = 0; n < resolved.length; n++) {
        if (childMask[n] == 0 ||
            nearest[n] < 0 ||
            nearest[n] == n ||
            (resolved[n] >= 0 && !automatic[resolved[n]])) {
          continue;
        }
        if (owners[n] >= 0 &&
            owners[n] != parent &&
            parents.contains(owners[n]) &&
            parents.indexOf(owners[n]) < parents.indexOf(parent)) {
          continue;
        }
        owners[n] = parent;
        if (resolved[n] == parent) {
          final i = n * 4, a = pixels[i + 3];
          final light =
              (.2126 * pixels[i] +
                      .7152 * pixels[i + 1] +
                      .0722 * pixels[i + 2]) *
                  a /
                  255 +
              255 -
              a;
          if (childMask[n] != 0 && light >= 210) replace[n] = 1;
        }
        colors.setRange(n * 4, n * 4 + 4, colors, nearest[n] * 4);
      }
      // Nearest-neighbour extrapolation leaves vertical/horizontal streaks of
      // border antialiasing and hatching across removed lettering. Estimate a
      // supported local surface from the dominant colour of its surrounding
      // samples instead. This affects only hidden underpainting; the child
      // retains every original source pixel, texture and intentional white.
      for (final entry in crops.indexed) {
        final r = entry.$2;
        if (entry.$1 == parent ||
            !automatic[entry.$1] ||
            !crops[parent].contains(r.topLeft) ||
            !crops[parent].contains(r.bottomRight)) {
          continue;
        }
        final left = (r.left * width).floor().clamp(0, width),
            right = (r.right * width).ceil().clamp(0, width),
            top = (r.top * height).floor().clamp(0, height),
            bottom = (r.bottom * height).ceil().clamp(0, height);
        final buckets = <int, List<int>>{};
        for (
          var y = (top - 6).clamp(0, height);
          y < (bottom + 6).clamp(0, height);
          y++
        ) {
          for (
            var x = (left - 6).clamp(0, width);
            x < (right + 6).clamp(0, width);
            x++
          ) {
            final n = y * width + x;
            if (childMask[n] != 0 || nearest[n] != n || owners[n] != parent) {
              continue;
            }
            final i = n * 4;
            final key =
                (colors[i] ~/ 32) |
                ((colors[i + 1] ~/ 32) << 3) |
                ((colors[i + 2] ~/ 32) << 6) |
                ((colors[i + 3] ~/ 32) << 9);
            final bucket = buckets.putIfAbsent(key, () => [0, 0, 0, 0, 0]);
            bucket[4]++;
            for (var c = 0; c < 4; c++) {
              bucket[c] += colors[i + c];
            }
          }
        }
        if (buckets.isEmpty) continue;
        final dominant = buckets.values.reduce((a, b) => a[4] >= b[4] ? a : b);
        if (dominant[4] < 8) continue;
        for (var y = top; y < bottom; y++) {
          for (var x = left; x < right; x++) {
            final n = y * width + x;
            if (owners[n] != parent ||
                (resolved[n] >= 0 && !automatic[resolved[n]])) {
              continue;
            }
            for (var c = 0; c < 4; c++) {
              colors[n * 4 + c] = (dominant[c] / dominant[4]).round();
            }
          }
        }
      }
    }
  }
  return {
    'surfaceOwners': owners,
    'surfaceColors': colors,
    'surfaceReplace': replace,
    'resolvedOwners': ?resolved,
  };
}
