import 'dart:ui';

/// Tools create ordinary vector graphics; selection keeps existing gestures.
enum DrawingTool {
  select,
  freehand,
  line,
  arrow,
  rectangle,
  ellipse,
  singleUnderline,
  doubleUnderline,
  wavyUnderline,
  flourish,
  zigzag,
  hatching,
  scribble,
  curvedArrow,
  ovalRing,
  emphasis,
  bracket,
  underbrace,
  checkmark,
  cross,
  spiral,
  corners;

  bool get isPreset => index >= singleUnderline.index;
}

class DrawingStyle {
  const DrawingStyle({this.color = 0xff1565c0, this.width = 4});
  final int color;
  final double width;
}

class DrawingStroke {
  DrawingStroke({
    required this.tool,
    required this.style,
    required List<Offset> points,
    this.options = const DrawingShapeOptions(),
  }) : points = List.unmodifiable(points);
  final DrawingShapeOptions options;
  final DrawingTool tool;
  final DrawingStyle style;
  final List<Offset> points;
}

/// Bounded parameters; defaults preserve every original template command.
class DrawingShapeOptions {
  const DrawingShapeOptions({
    this.curvature = 1,
    this.headScale = 1,
    this.reverse = false,
  });
  final double curvature, headScale;
  final bool reverse;
  DrawingShapeOptions copyWith({
    double? curvature,
    double? headScale,
    bool? reverse,
  }) => DrawingShapeOptions(
    curvature: curvature ?? this.curvature,
    headScale: headScale ?? this.headScale,
    reverse: reverse ?? this.reverse,
  );
  DrawingShapeOptions get bounded {
    if (curvature.isFinite &&
        curvature >= 0 &&
        curvature <= 2 &&
        headScale.isFinite &&
        headScale >= .4 &&
        headScale <= 2.4) {
      return this;
    }
    return DrawingShapeOptions(
      curvature: curvature.isFinite ? curvature.clamp(0, 2).toDouble() : 1,
      headScale: headScale.isFinite ? headScale.clamp(.4, 2.4).toDouble() : 1,
      reverse: reverse,
    );
  }

  bool get isDefault => curvature == 1 && headScale == 1 && !reverse;
}
