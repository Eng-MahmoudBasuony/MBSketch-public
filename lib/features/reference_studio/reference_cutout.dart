import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute;

import 'dart:ui';

/// Contours are normalized to the element crop, with disjoint loops allowed.
/// They clip original pixels; they never redraw or invent occluded artwork.
List<List<Offset>> readCutoutContours(Object? value) {
  if (value == null) return const [];
  if (value is! List || value.length > 64) {
    throw const FormatException('Invalid cutout contours');
  }
  return List.unmodifiable(
    value.map((loop) {
      if (loop is! List || loop.length < 3 || loop.length > 256) {
        throw const FormatException('Invalid cutout contour');
      }
      final points = List<Offset>.unmodifiable(
        loop.map((p) {
          if (p is! List ||
              p.length != 2 ||
              p.any((v) => v is! num || !v.isFinite || v < 0 || v > 1)) {
            throw const FormatException('Invalid cutout point');
          }
          return Offset((p[0] as num).toDouble(), (p[1] as num).toDouble());
        }),
      );
      if (!hasCutoutArea(points)) {
        throw const FormatException('Empty cutout contour');
      }
      return points;
    }),
  );
}

bool hasCutoutArea(List<Offset> points) {
  if (points.length < 3) return false;
  var area = 0.0;
  for (var i = 0; i < points.length; i++) {
    final a = points[i], b = points[(i + 1) % points.length];
    area += a.dx * b.dy - b.dx * a.dy;
  }
  return area.abs() > 1e-10;
}

List<List<List<double>>> cutoutJson(List<List<Offset>> contours) => [
  for (final loop in contours)
    [
      for (final p in loop) [p.dx, p.dy],
    ],
];

Path cutoutPath(List<List<Offset>> contours, Size size) {
  // Consistent winding makes separately drawn loops additive even when the
  // user traced one clockwise and another counter-clockwise.
  final path = Path();
  for (final loop in contours) {
    var area = 0.0;
    for (var i = 0; i < loop.length; i++) {
      final a = loop[i], b = loop[(i + 1) % loop.length];
      area += a.dx * b.dy - b.dx * a.dy;
    }
    final points = area < 0 ? loop.reversed : loop;
    path.addPolygon([
      for (final p in points) Offset(p.dx * size.width, p.dy * size.height),
    ], true);
  }
  return path;
}

Future<Uint8List> isolateReferencePixels(
  Uint8List png,
  List<List<Offset>> contours,
) async {
  if (contours.isEmpty) return png;
  final codec = await instantiateImageCodec(png);
  final image = (await codec.getNextFrame()).image;
  codec.dispose();
  final recorder = PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.clipPath(
    cutoutPath(contours, Size(image.width.toDouble(), image.height.toDouble())),
  );
  canvas.drawImage(image, Offset.zero, Paint());
  final picture = recorder.endRecording();
  try {
    final isolated = await picture.toImage(image.width, image.height);
    try {
      return (await isolated.toByteData(format: ImageByteFormat.png))!.buffer
          .asUint8List();
    } finally {
      isolated.dispose();
    }
  } finally {
    picture.dispose();
    image.dispose();
  }
}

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

/// Restore source detail omitted by AI contours inside their approved crops.
/// Manual contours never grow. Propagation starts from the existing ownership,
/// so a disconnected dot or a clipped letter follows its nearby element.
Int16List completeAutomaticCutoutOwnership(Map<String, Object> input) {
  final owners = automaticCutoutOwnership(input);
  final automatic = input['automatic'] as List<bool>;
  if (!automatic.any((v) => v)) return owners;
  final crops = input['crops'] as List<Rect>;
  final ids = input['ids'] as List<String>;
  final width = input['width'] as int, height = input['height'] as int;
  final pixels = input['pixels'] as Uint8List;
  final expanded = Int16List.fromList(owners);
  final queue = <int>[];
  for (var n = 0; n < owners.length; n++) {
    if (owners[n] >= 0 && automatic[owners[n]]) queue.add(n);
  }
  bool contains(int label, int n) => crops[label].contains(
    Offset((n % width + .5) / width, (n ~/ width + .5) / height),
  );
  for (var head = 0; head < queue.length; head++) {
    final n = queue[head], label = expanded[n];
    for (final next in [
      if (n % width > 0) n - 1,
      if (n % width + 1 < width) n + 1,
      if (n >= width) n - width,
      if (n + width < owners.length) n + width,
    ]) {
      if (expanded[next] >= 0 || !contains(label, next)) continue;
      expanded[next] = label;
      queue.add(next);
    }
  }
  final priority = List.generate(crops.length, (i) => i)
    ..removeWhere((i) => !automatic[i])
    ..sort((a, b) {
      final area = (crops[a].width * crops[a].height).compareTo(
        crops[b].width * crops[b].height,
      );
      return area != 0 ? area : ids[a].compareTo(ids[b]);
    });
  for (var n = 0; n < owners.length; n++) {
    if (owners[n] >= 0 || pixels[n * 4 + 3] == 0) continue;
    if (expanded[n] >= 0) {
      owners[n] = expanded[n];
    } else {
      // An entirely missed component still belongs to a containing AI crop.
      for (final label in priority) {
        if (contains(label, n)) {
          owners[n] = label;
          break;
        }
      }
    }
  }
  // Complete a child's connected ink, not its entire rectangular crop. A
  // proposed text box may overlap a frame border; that border has no child ink
  // seed and must stay intact on its enclosing panel.
  for (final child in priority) {
    final parents = priority
        .where(
          (parent) =>
              parent != child &&
              crops[parent].width * crops[parent].height >
                  crops[child].width * crops[child].height &&
              crops[parent].contains(crops[child].topLeft) &&
              crops[parent].contains(crops[child].bottomRight),
        )
        .toSet();
    if (parents.isEmpty) continue;
    final r = crops[child];
    final left = (r.left * width).ceil().clamp(0, width),
        right = (r.right * width).floor().clamp(0, width),
        top = (r.top * height).ceil().clamp(0, height),
        bottom = (r.bottom * height).floor().clamp(0, height);
    for (var y = top; y < bottom; y++) {
      for (var x = left; x < right; x++) {
        final n = y * width + x, i = n * 4;
        final channels = [pixels[i], pixels[i + 1], pixels[i + 2]]..sort();
        if (parents.contains(owners[n]) &&
            pixels[i + 3] > 0 &&
            channels.last - channels.first > 20) {
          owners[n] = child;
        }
      }
    }
    final seen = <int>{};
    bool ink(int n) {
      final i = n * 4;
      final channels = [pixels[i], pixels[i + 1], pixels[i + 2]]..sort();
      final light =
          .2126 * pixels[i] + .7152 * pixels[i + 1] + .0722 * pixels[i + 2];
      return pixels[i + 3] > 32 &&
          (light < 145 ||
              (channels.last - channels.first <= 12 && light < 210));
    }

    for (var y = top; y < bottom; y++) {
      for (var x = left; x < right; x++) {
        final start = y * width + x;
        if (seen.contains(start) || !ink(start)) continue;
        final component = <int>[start];
        seen.add(start);
        var edge = false, foreign = false;
        for (var head = 0; head < component.length; head++) {
          final n = component[head], xx = n % width, yy = n ~/ width;
          foreign |=
              owners[n] >= 0 &&
              owners[n] != child &&
              !parents.contains(owners[n]);
          edge |=
              xx == left || xx == right - 1 || yy == top || yy == bottom - 1;
          for (var dy = -1; dy <= 1; dy++) {
            for (var dx = -1; dx <= 1; dx++) {
              final nx = xx + dx, ny = yy + dy;
              if (nx < left || nx >= right || ny < top || ny >= bottom) {
                continue;
              }
              final next = ny * width + nx;
              if (!seen.contains(next) && ink(next)) {
                seen.add(next);
                component.add(next);
              }
            }
          }
        }
        if (foreign || edge) continue;
        for (final n in component) {
          if (parents.contains(owners[n])) owners[n] = child;
        }
      }
    }
  }
  // A continuous outline may cross several approximate boxes. Retain that
  // connected stroke with its strongly supported owner instead of cutting a
  // frame/folder edge into a neighbouring label or arrow. Mixed evidence and
  // any manual component keep their existing ownership.
  final visited = Uint8List(owners.length);
  bool solidInk(int n) {
    final i = n * 4;
    final channels = [pixels[i], pixels[i + 1], pixels[i + 2]]..sort();
    return pixels[i + 3] > 160 &&
        channels.last - channels.first <= 24 &&
        .2126 * pixels[i] + .7152 * pixels[i + 1] + .0722 * pixels[i + 2] < 145;
  }

  for (var start = 0; start < owners.length; start++) {
    if (visited[start] != 0 || !solidInk(start)) continue;
    final component = <int>[start], votes = <int, int>{};
    visited[start] = 1;
    var manual = false;
    for (var head = 0; head < component.length; head++) {
      final n = component[head],
          x = n % width,
          y = n ~/ width,
          label = owners[n];
      if (label >= 0) {
        votes[label] = (votes[label] ?? 0) + 1;
        manual |= !automatic[label];
      }
      for (var dy = -1; dy <= 1; dy++) {
        for (var dx = -1; dx <= 1; dx++) {
          final nx = x + dx, ny = y + dy;
          if (nx < 0 || nx >= width || ny < 0 || ny >= height) continue;
          final next = ny * width + nx;
          if (visited[next] == 0 && solidInk(next)) {
            visited[next] = 1;
            component.add(next);
          }
        }
      }
    }
    if (manual || votes.isEmpty) continue;
    final winner = votes.entries.reduce((a, b) => a.value >= b.value ? a : b);
    if (winner.value < component.length * .8) continue;
    for (final n in component) {
      if (contains(winner.key, n)) owners[n] = winner.key;
    }
  }
  // Soft strokes beside opaque frames must not become one connected object.
  // Preserve a strongly supported component within its source-opacity band;
  // then attach its antialiased fringe to the same local painted surface.
  final stable = Uint8List(owners.length);
  visited.fillRange(0, visited.length, 0);
  int band(int n) {
    final i = n * 4, a = pixels[i + 3];
    if (a < 96) return -1;
    final r = pixels[i], g = pixels[i + 1], b = pixels[i + 2];
    final high = r > g ? (r > b ? r : b) : (g > b ? g : b);
    final low = r < g ? (r < b ? r : b) : (g < b ? g : b);
    if (high - low <= 24 && .2126 * r + .7152 * g + .0722 * b < 145) {
      return a >= 240 ? 0 : 1;
    }
    if (a >= 160 && high - low > 24) {
      final hue = r == high ? 0 : (g == high ? 1 : 2);
      return 2 + hue + (high - low > 120 ? 3 : 0);
    }
    return -1;
  }

  for (var start = 0; start < owners.length; start++) {
    final kind = band(start);
    if (visited[start] != 0 || kind < 0) continue;
    final component = <int>[start], votes = <int, int>{};
    visited[start] = 1;
    var manual = false;
    for (var head = 0; head < component.length; head++) {
      final n = component[head], x = n % width, y = n ~/ width;
      final owner = owners[n];
      if (owner >= 0) {
        votes[owner] = (votes[owner] ?? 0) + 1;
        manual |= !automatic[owner];
      }
      for (var dy = -1; dy <= 1; dy++) {
        for (var dx = -1; dx <= 1; dx++) {
          final xx = x + dx, yy = y + dy;
          if (xx < 0 || xx >= width || yy < 0 || yy >= height) continue;
          final next = yy * width + xx;
          if (visited[next] == 0 && band(next) == kind) {
            visited[next] = 1;
            component.add(next);
          }
        }
      }
    }
    if (manual || votes.isEmpty || component.length < 12) continue;
    final winner = votes.entries.reduce((a, b) => a.value >= b.value ? a : b);
    if (winner.value < component.length * .7 ||
        component.any((n) => !contains(winner.key, n))) {
      continue;
    }
    for (final n in component) {
      owners[n] = winner.key;
      stable[n] = 1;
    }
  }
  final beforeFringe = Int16List.fromList(owners);
  for (var n = 0; n < owners.length; n++) {
    final i = n * 4;
    if (pixels[i + 3] == 0 ||
        stable[n] != 0 ||
        (owners[n] >= 0 && !automatic[owners[n]])) {
      continue;
    }
    final x = n % width, y = n ~/ width;
    var best = double.infinity, winner = -1;
    for (var dy = -3; dy <= 3; dy++) {
      for (var dx = -3; dx <= 3; dx++) {
        final xx = x + dx, yy = y + dy;
        if (xx < 0 || xx >= width || yy < 0 || yy >= height) continue;
        final next = yy * width + xx, label = beforeFringe[next];
        if (stable[next] == 0 || label < 0 || !contains(label, n)) continue;
        var difference = 0;
        for (var c = 0; c < 3; c++) {
          final d = pixels[i + c] - pixels[next * 4 + c];
          difference += d * d;
        }
        if (difference > 4800) continue;
        final cost = (dx * dx + dy * dy) + difference / 1600;
        if (cost < best) {
          best = cost;
          winner = label;
        }
      }
    }
    if (winner >= 0) owners[n] = winner;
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

/// Apply joint ownership to existing cutout pixels without resampling colours.
Future<Uint8List> applyCutoutOwnership(
  Uint8List png,
  Rect crop,
  Int16List owners,
  int label,
  int boardWidth,
  int boardHeight, {
  Uint8List? unmasked,
  Map<String, Object>? surfaces,
}) async {
  final codec = await instantiateImageCodec(png);
  final image = (await codec.getNextFrame()).image;
  codec.dispose();
  try {
    final raw = (await image.toByteData(format: ImageByteFormat.rawRgba))!;
    Uint8List? sourcePixels;
    if (unmasked != null) {
      final sourceCodec = await instantiateImageCodec(unmasked);
      final source = (await sourceCodec.getNextFrame()).image;
      sourceCodec.dispose();
      try {
        if (source.width != image.width || source.height != image.height) {
          throw const FormatException('Cutout size mismatch');
        }
        sourcePixels = (await source.toByteData(
          format: ImageByteFormat.rawRgba,
        ))!.buffer.asUint8List();
      } finally {
        source.dispose();
      }
    }
    final pixels = await compute(_ownedPixels, <String, Object>{
      ...?surfaces,
      'source': ?sourcePixels,
      'pixels': raw.buffer.asUint8List(),
      'width': image.width,
      'height': image.height,
      'crop': crop,
      'owners': owners,
      'label': label,
      'boardWidth': boardWidth,
      'boardHeight': boardHeight,
    });
    final ready = Completer<Image>();
    decodeImageFromPixels(
      pixels,
      image.width,
      image.height,
      PixelFormat.rgba8888,
      ready.complete,
    );
    final output = await ready.future;
    try {
      return (await output.toByteData(format: ImageByteFormat.png))!.buffer
          .asUint8List();
    } finally {
      output.dispose();
    }
  } finally {
    image.dispose();
  }
}

Uint8List _ownedPixels(Map<String, Object> input) {
  final pixels = input['pixels'] as Uint8List;
  final width = input['width'] as int, height = input['height'] as int;
  final boardWidth = input['boardWidth'] as int,
      boardHeight = input['boardHeight'] as int;
  final crop = input['crop'] as Rect, owners = input['owners'] as Int16List;
  final label = input['label'] as int;
  final source = input['source'] as Uint8List?;
  final surfaceOwners = input['surfaceOwners'] as Int16List?;
  final surfaceColors = input['surfaceColors'] as Uint8List?;
  final surfaceReplace = input['surfaceReplace'] as Uint8List?;
  for (var y = 0; y < height; y++) {
    final by = ((crop.top + (y + .5) / height * crop.height) * boardHeight)
        .floor()
        .clamp(0, boardHeight - 1);
    for (var x = 0; x < width; x++) {
      final bx = ((crop.left + (x + .5) / width * crop.width) * boardWidth)
          .floor()
          .clamp(0, boardWidth - 1);
      final boardIndex = by * boardWidth + bx;
      if (owners[boardIndex] == label && source != null) {
        final n = (y * width + x) * 4;
        pixels.setRange(n, n + 4, source, n);
      } else if (owners[by * boardWidth + bx] >= 0 &&
          owners[by * boardWidth + bx] != label) {
        final n = (y * width + x) * 4;
        pixels.fillRange(n, n + 4, 0);
      }
      if (surfaceOwners?[boardIndex] == label &&
          surfaceReplace?[boardIndex] == 1 &&
          surfaceColors != null) {
        final n = (y * width + x) * 4;
        pixels.setRange(n, n + 4, surfaceColors, boardIndex * 4);
      }
      if (surfaceOwners?[boardIndex] == label &&
          surfaceColors != null &&
          owners[boardIndex] != label) {
        final n = (y * width + x) * 4, alpha = pixels[n + 3];
        for (var c = 0; c < 3; c++) {
          pixels[n + c] =
              (pixels[n + c] +
                      surfaceColors[boardIndex * 4 + c] * (255 - alpha) / 255)
                  .round()
                  .clamp(0, 255);
        }
        pixels[n + 3] =
            (alpha + surfaceColors[boardIndex * 4 + 3] * (255 - alpha) / 255)
                .round();
      }
    }
  }
  return pixels;
}
