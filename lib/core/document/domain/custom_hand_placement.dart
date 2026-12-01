import 'dart:ui';

/// Optional calibration for imported hand images. Legacy images keep their
/// top-left anchor and original size until the user explicitly calibrates them.
class CustomHandPlacement {
  const CustomHandPlacement._(this.tipX, this.tipY, this.scale);
  static const legacy = CustomHandPlacement._(0, 0, 1);
  // Supports both compact pen cutouts and large high-resolution hand photos.
  static const minScale = .05;
  static const maxScale = 2.0;

  factory CustomHandPlacement({
    required double tipX,
    required double tipY,
    required double scale,
  }) {
    if (!tipX.isFinite ||
        !tipY.isFinite ||
        !scale.isFinite ||
        tipX < 0 ||
        tipX > 1 ||
        tipY < 0 ||
        tipY > 1 ||
        scale < minScale ||
        scale > maxScale) {
      throw ArgumentError('Invalid custom hand placement.');
    }
    return CustomHandPlacement._(tipX, tipY, scale);
  }

  final double tipX, tipY, scale;

  @override
  bool operator ==(Object other) =>
      other is CustomHandPlacement &&
      other.tipX == tipX &&
      other.tipY == tipY &&
      other.scale == scale;
  @override
  int get hashCode => Object.hash(tipX, tipY, scale);

  Rect placement(Offset point, Size imageSize, double poseScale) {
    final size = imageSize * (poseScale * scale);
    return (point - Offset(size.width * tipX, size.height * tipY)) & size;
  }

  Map<String, double> toJson() => {'tipX': tipX, 'tipY': tipY, 'scale': scale};

  static CustomHandPlacement fromJson(Object? value) {
    if (value is! Map) return legacy;
    try {
      return CustomHandPlacement(
        tipX: (value['tipX'] as num).toDouble(),
        tipY: (value['tipY'] as num).toDouble(),
        scale: (value['scale'] as num).toDouble(),
      );
    } on ArgumentError {
      return legacy;
    } on TypeError {
      return legacy;
    }
  }
}
