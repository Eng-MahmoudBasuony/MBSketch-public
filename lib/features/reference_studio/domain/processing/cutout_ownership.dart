import 'dart:typed_data';
import 'dart:ui';

/// Scan filled contours at source-pixel centres, ignoring exterior paper.
/// The UI isolates this work so detailed boards do not block interaction.
bool overlappingCutoutPixels(Map<String, Object> input) =>
    firstCutoutOverlap(input) != null;

(int, int)? firstCutoutOverlap(Map<String, Object> input) {
  final memberships = _cutoutMemberships(input);
  for (final bits in memberships) {
    if (bits != 0 && bits & (bits - 1) != 0) {
      final first = (bits & -bits).bitLength - 1;
      return (first, (bits ^ (1 << first)).bitLength - 1);
    }
  }
  return null;
}

/// Keep the colour-aware refinement whenever it has sufficient evidence.
/// Otherwise partition the original selected pixels deterministically: a tight
/// element takes precedence over an enclosing panel, with stable IDs breaking
/// exact ties. This resolves ownership, not the semantic meaning of a stroke.
/// No selected pixel is dropped and no pixel outside the masks is invented.
Int16List automaticCutoutOwnership(Map<String, Object> input) {
  final refined = resolveCutoutOwnership(input);
  if (refined != null) return refined;
  final memberships = _cutoutMemberships(input);
  final masks = input['masks'] as List<List<List<Offset>>>;
  final ids = input['ids'] as List<String>;
  if (ids.length != masks.length || ids.toSet().length != ids.length) {
    throw const FormatException('Invalid cutout identities');
  }
  final areas = List.filled(masks.length, 0);
  for (final bits in memberships) {
    for (var label = 0; label < masks.length; label++) {
      if (bits & (1 << label) != 0) areas[label]++;
    }
  }
  final priority = List.generate(masks.length, (i) => i)
    ..sort((a, b) {
      final size = areas[a].compareTo(areas[b]);
      return size != 0 ? size : ids[a].compareTo(ids[b]);
    });
  final owners = Int16List(memberships.length)
    ..fillRange(0, memberships.length, -1);
  for (var n = 0; n < memberships.length; n++) {
    for (final label in priority) {
      if (memberships[n] & (1 << label) != 0) {
        owners[n] = label;
        break;
      }
    }
  }
  return owners;
}

/// A joint, seeded geodesic partition. Shared pixels and a small boundary
/// band can change owner; unique interiors and disconnected details seed it.
/// Crossing a colour edge costs more than following the same painted surface.
/// This is boundary refinement, not a replacement for semantic contours.
Int16List? resolveCutoutOwnership(Map<String, Object> input) {
  final originalMemberships = _cutoutMemberships(input);
  final memberships = Uint32List.fromList(originalMemberships);
  final width = input['width'] as int, height = input['height'] as int;
  final crops = input['crops'] as List<Rect>?;
  // Let nearby outlines compete across a small source-resolution boundary
  // band. Restrict the result to selected ink and each original crop.
  final radius = (width / 200).round().clamp(1, 8);
  var expanded = Uint32List.fromList(originalMemberships);
  for (var step = 0; step < radius; step++) {
    final next = Uint32List.fromList(expanded);
    for (var n = 0; n < expanded.length; n++) {
      var bits = expanded[n];
      if (n % width > 0) bits |= expanded[n - 1];
      if (n % width + 1 < width) bits |= expanded[n + 1];
      if (n >= width) bits |= expanded[n - width];
      if (n + width < expanded.length) bits |= expanded[n + width];
      next[n] = bits;
    }
    expanded = next;
  }
  for (var n = 0; n < memberships.length; n++) {
    if (originalMemberships[n] == 0) continue;
    var candidates = expanded[n];
    if (crops != null && candidates != originalMemberships[n]) {
      for (var label = 0; label < crops.length; label++) {
        if (!crops[label].contains(
          Offset((n % width + .5) / width, (n ~/ width + .5) / height),
        )) {
          candidates &= ~(1 << label);
        }
      }
    }
    memberships[n] = candidates;
  }
  final pixels = input['pixels'] as Uint8List;
  final masks = input['masks'] as List<List<List<Offset>>>;
  final owner = Int16List(memberships.length)
    ..fillRange(0, memberships.length, -1);
  final shared = <int>[];
  final seeds = List.filled(masks.length, 0);
  for (var n = 0; n < memberships.length; n++) {
    final bits = memberships[n];
    if (bits == 0) continue;
    if (bits & (bits - 1) == 0) {
      owner[n] = bits.bitLength - 1;
      seeds[owner[n]]++;
    } else {
      shared.add(n);
    }
  }
  if (shared.isEmpty) return owner;
  // Identical/nested outlines without unique evidence cannot be resolved safely.
  for (final n in shared) {
    for (var label = 0; label < masks.length; label++) {
      if (memberships[n] & (1 << label) != 0 && seeds[label] == 0) return null;
    }
  }
  Iterable<int> neighbours(int n) sync* {
    if (n % width > 0) yield n - 1;
    if (n % width + 1 < width) yield n + 1;
    if (n >= width) yield n - width;
    if (n + width < memberships.length) yield n + width;
  }

  double cost(int a, int b) {
    var difference = 0;
    for (var c = 0; c < 3; c++) {
      final d = pixels[a * 4 + c] - pixels[b * 4 + c];
      difference += d * d;
    }
    return 1 + difference / 24;
  }

  final best = <int, double>{};
  for (var label = 0; label < masks.length; label++) {
    final bit = 1 << label, distance = <int, double>{}, queue = <int>[];
    for (final n in shared) {
      if (memberships[n] & bit == 0) continue;
      for (final adjacent in neighbours(n)) {
        if (memberships[adjacent] != bit) continue;
        final d = cost(n, adjacent);
        if (d < (distance[n] ?? double.infinity)) distance[n] = d;
      }
      if (distance.containsKey(n)) queue.add(n);
    }
    for (var head = 0; head < queue.length; head++) {
      final n = queue[head];
      for (final adjacent in neighbours(n)) {
        final bits = memberships[adjacent];
        if (bits & bit == 0 || bits & (bits - 1) == 0) continue;
        final d = distance[n]! + cost(n, adjacent);
        if (d < (distance[adjacent] ?? double.infinity)) {
          distance[adjacent] = d;
          queue.add(adjacent);
        }
      }
    }
    for (final entry in distance.entries) {
      final previous = best[entry.key] ?? double.infinity;
      if (entry.value < previous) {
        best[entry.key] = entry.value;
        owner[entry.key] = label;
      } else if (entry.value == previous) {
        // A true tie has no image evidence; do not use drawing order.
        owner[entry.key] = -1;
      }
    }
  }
  for (final n in shared) {
    final original = originalMemberships[n];
    if (owner[n] < 0 && original & (original - 1) == 0) {
      owner[n] = original.bitLength - 1;
    }
  }
  if (shared.any((n) => owner[n] < 0)) return null;
  return owner;
}

Uint32List _cutoutMemberships(Map<String, Object> input) {
  final pixels = input['pixels'] as Uint8List;
  final width = input['width'] as int, height = input['height'] as int;
  final masks = input['masks'] as List<List<List<Offset>>>;
  if (masks.length > 32 ||
      width <= 0 ||
      height <= 0 ||
      pixels.length != width * height * 4) {
    throw const FormatException('Invalid cutout raster');
  }
  final membership = Uint32List(width * height);
  for (var index = 0; index < masks.length; index++) {
    for (final contour in masks[index]) {
      final points = [
        for (final p in contour) Offset(p.dx * width, p.dy * height),
      ];
      var top = height.toDouble(), bottom = 0.0;
      for (final p in points) {
        if (p.dy < top) top = p.dy;
        if (p.dy > bottom) bottom = p.dy;
      }
      for (
        var y = top.floor().clamp(0, height);
        y < bottom.ceil().clamp(0, height);
        y++
      ) {
        final line = y + .5, crossings = <double>[];
        for (var i = 0; i < points.length; i++) {
          final a = points[i], b = points[(i + 1) % points.length];
          if ((a.dy > line) != (b.dy > line)) {
            crossings.add(a.dx + (line - a.dy) * (b.dx - a.dx) / (b.dy - a.dy));
          }
        }
        crossings.sort();
        for (var n = 0; n + 1 < crossings.length; n += 2) {
          final left = (crossings[n] - .5).ceil().clamp(0, width),
              right = (crossings[n + 1] - .5).ceil().clamp(0, width);
          for (var x = left; x < right; x++) {
            final pixel = y * width + x;
            if (pixels[pixel * 4 + 3] == 0) continue;
            membership[pixel] |= 1 << index;
          }
        }
      }
    }
  }
  return membership;
}
