import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import '../document/domain/custom_hand_placement.dart';
import '../document/domain/drawing_hands.dart';
import 'hand_profile.dart';
import 'imported_hand_profile.dart';
import 'landmark_profile.dart';
import 'marker_profiles.dart';
import 'pencil_profiles.dart';
import 'wrist_motion.dart';

/// Cache built-in rigs by asset and custom rigs by their saved placement.
final class HandRig {
  static final _profiles = {...pencilProfiles, ...markerProfiles};
  static final _cache = <String, HandRig>{};

  static ({String asset, Offset tip, HandProfile profile})? template(int id) {
    if (id < 0) return null;
    final index = id - 6;
    final hand = index >= 0 && index < additionalHands.length
        ? additionalHands[index]
        : null;
    final asset =
        hand?.asset ??
        (id < legacyHandAssets.length ? legacyHandAssets[id] : null);
    final profile = _profiles[asset];
    if (asset == null || profile == null) return null;
    return (asset: asset, tip: hand?.tip ?? Offset.zero, profile: profile);
  }

  static HandRig? resolve(int id, Size source) {
    final entry = template(id);
    if (entry == null || entry.profile.size != source) return null;
    return _cache.putIfAbsent(
      entry.asset,
      () => HandRig._(entry.profile, entry.tip),
    );
  }

  static final _imports = Expando<HandRig>();
  static HandRig? imported(CustomHandPlacement placement, Size size) {
    if (placement.sourceSize != size) return null;
    final cached = _imports[placement];
    if (cached != null) return cached;
    final tip = Offset(
      placement.tipX * size.width,
      placement.tipY * size.height,
    );
    final profile = _profile(placement);
    if (profile == null ||
        (tip - profile.cap).distance < size.longestSide * .04) {
      return null;
    }
    return _imports[placement] = HandRig._(profile, tip);
  }

  static HandProfile? _profile(CustomHandPlacement placement) {
    if (placement.landmarks case final grip?) return LandmarkProfile(grip);
    final fit = placement.fit;
    final ref = _profiles[fit?.asset];
    return fit == null || ref == null ? null : ImportedHandProfile(fit, ref);
  }

  final HandProfile profile;
  final Offset tip;
  late final Float32List coordinates;
  late final Uint16List triangles;
  late final _index = _Joint(profile.index.pivot);
  late final _thumb = _Joint(profile.thumb.pivot);
  late final _middle = _Joint(profile.middle.pivot);
  late final _wrist = _Joint(profile.wrist);
  late final _distal = _Joint(profile.distal?.pivot ?? Offset.zero);

  HandRig._(this.profile, this.tip) {
    final Size(:width, :height) = profile.size;
    final columns = profile.columns, rows = profile.rows;
    coordinates = Float32List(2 * (columns + 1) * (rows + 1));
    triangles = Uint16List(columns * rows * 6);
    var cursor = 0;
    for (var y = 0; y <= rows; y++) {
      for (var x = 0; x <= columns; x++) {
        final i = y * (columns + 1) + x;
        final p = Offset(width * x / columns, height * y / rows);
        coordinates[2 * i] = p.dx;
        coordinates[2 * i + 1] = p.dy;
        _bind(2 * i, p);
        if (x == columns || y == rows) continue;
        final down = i + columns + 1;
        for (final v in [i, i + 1, down, down, i + 1, down + 1]) {
          triangles[cursor++] = v;
        }
      }
    }
  }

  void _bind(int i, Offset p) {
    final free = profile.mobility(p, tip);
    if (free == 0) return;
    final flex = free * profile.gain;
    _index.bind(i, p, flex * profile.index.weight(p));
    if (profile.distal case final pad?) {
      _distal.bind(i, p, flex * pad.weight(p));
    }
    _thumb.bind(i, p, flex * profile.thumb.weight(p));
    _middle.bind(i, p, flex * profile.middle.weight(p));
    _wrist.bind(i, p, free * profile.wristWeight(p));
  }

  Float32List positions(JointPose pose) {
    final result = Float32List.fromList(coordinates);
    if (profile.mirrored) {
      pose = (
        index: -pose.index,
        thumb: -pose.thumb,
        middle: -pose.middle,
        wrist: -pose.wrist,
      );
    }
    _index.rotate(result, pose.index);
    _distal.rotate(result, -pose.index * .6);
    _thumb.rotate(result, pose.thumb);
    _middle.rotate(result, pose.middle);
    _wrist.rotate(result, pose.wrist);
    return result;
  }
}

final class _Joint {
  _Joint(this.pivot);
  final Offset pivot;
  final _weights = <({int i, Offset arm})>[];

  void bind(int i, Offset point, double weight) {
    if (weight > 0) _weights.add((i: i, arm: (point - pivot) * weight));
  }

  void rotate(Float32List points, double angle) {
    final c = math.cos(angle) - 1, s = math.sin(angle);
    for (final w in _weights) {
      points[w.i] += w.arm.dx * c - w.arm.dy * s;
      points[w.i + 1] += w.arm.dx * s + w.arm.dy * c;
    }
  }
}
