import 'dart:typed_data';
import 'dart:ui';

import 'cutout_ownership.dart';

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
