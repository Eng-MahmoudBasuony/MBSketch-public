enum PenStyle { classic, pencil, marker, ballpoint, brush }

/// Pressure sensitivity is a percentage of each nib's full response.
typedef PenInk = ({PenStyle style, int strength});

const defaultPenInk = (style: PenStyle.classic, strength: 100);

PenInk decodePenInk(Object? data) {
  if (data is! Map) return defaultPenInk;
  final strength = data['strength'];
  return (
    style: PenStyle.values.firstWhere(
      (style) => style.name == data['style'],
      orElse: () => PenStyle.classic,
    ),
    strength: strength is num && strength.isFinite
        ? strength.clamp(0, 100).round()
        : defaultPenInk.strength,
  );
}
