import 'dart:ui';

/// Source pixels, independent of display DPI, project zoom and hand scale.
typedef FingerAxis = ({Offset base, Offset pad});
typedef GripLandmarks = ({
  Size size,
  Offset cap,
  double radius,
  Offset wrist,
  FingerAxis index,
  Offset? indexDip,
  FingerAxis thumb,
  FingerAxis middle,
  bool vision,
});

extension GripGeometry on GripLandmarks {
  Offset get palm => (index.base + thumb.base + middle.base) / 3;
  bool get mirrored {
    final arm = wrist - palm;
    final span = thumb.pad - index.pad;
    return arm.dx * span.dy - arm.dy * span.dx < 0;
  }

  Map<String, Object> toJson() {
    List<double> xy(Offset p) => [p.dx, p.dy];
    return {
      'size': [size.width, size.height],
      'cap': xy(cap),
      'radius': radius,
      'wrist': xy(wrist),
      'vision': vision,
      'index': xy(index.pad),
      if (indexDip case final dip?) 'indexDip': xy(dip),
      'indexBase': xy(index.base),
      'thumb': xy(thumb.pad),
      'thumbBase': xy(thumb.base),
      'middle': xy(middle.pad),
      'middleBase': xy(middle.base),
    };
  }
}

GripLandmarks? readLandmarks(Object? data) {
  if (data is! Map) return null;
  Offset point(String key) => switch (data[key]) {
    [final num x, final num y] => Offset(x.toDouble(), y.toDouble()),
    _ => Offset.infinite,
  };
  final dimensions = point('size');
  final size = Size(dimensions.dx, dimensions.dy);
  if (size.isEmpty || !size.isFinite || size.longestSide > 16384) return null;
  final radius = data['radius'];
  if (radius is! num ||
      !radius.isFinite ||
      radius <= 0 ||
      radius > size.longestSide * .15) {
    return null;
  }
  FingerAxis finger(String key) => (base: point('${key}Base'), pad: point(key));
  final grip = (
    size: size,
    cap: point('cap'),
    radius: radius.toDouble(),
    wrist: point('wrist'),
    index: finger('index'),
    indexDip: data.containsKey('indexDip') ? point('indexDip') : null,
    thumb: finger('thumb'),
    middle: finger('middle'),
    vision: data['vision'] == true,
  );
  return validatedGrip(grip);
}

GripLandmarks? validatedGrip(GripLandmarks grip) {
  final size = grip.size;
  bool inside(Offset p) => p.isFinite && (Offset.zero & size).contains(p);
  if (!inside(grip.cap) || !inside(grip.wrist)) return null;
  final length = size.longestSide;
  if (grip.indexDip case final dip?) {
    final span = (dip - grip.index.pad).distance;
    if (!inside(dip) || span < length * .012 || span > length * .32) {
      return null;
    }
  }
  for (final f in [grip.index, grip.thumb, grip.middle]) {
    final distance = (f.pad - f.base).distance;
    if (!inside(f.pad) ||
        !inside(f.base) ||
        distance < length * .012 ||
        distance > length * .48) {
      return null;
    }
  }
  if ((grip.palm - grip.wrist).distance < length * .045) return null;
  return grip;
}
