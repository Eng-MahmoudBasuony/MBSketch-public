import '../document/domain/pen_ink.dart';

typedef InkSample = ({double width, double density});

/// Shape and pigment response in artwork space, independent of frame time.
extension PenResponse on PenInk {
  InkSample sample(double pressure, double freshness) {
    final force = freshness * (strength.clamp(0, 100) / 100);
    final lift = force * (1 - pressure);
    return switch (style) {
      PenStyle.classic => (
        width: 1 - force * (.54 - .64 * pressure),
        density: 1 - force * .48 * (1 - pressure),
      ),
      PenStyle.pencil => (width: .88 - .38 * lift, density: .88 - .39 * lift),
      PenStyle.marker => (width: 1.85 - .48 * lift, density: .86 - .23 * lift),
      PenStyle.ballpoint => (width: .68 - .24 * lift, density: 1 - .22 * lift),
      PenStyle.brush => (
        width: 1.24 + force * (1.72 * pressure - 1.02),
        density: 1 - .56 * lift * lift,
      ),
    };
  }
}
