import 'dart:ui';

/// The template's image rectangle in uploaded texture coordinates.
/// A negative horizontal extent represents a mirrored grip.
typedef HandFit = ({
  String asset,
  Size size,
  Offset origin,
  Offset extent,
  Offset cap,
});

Map<String, Object> encodeHandFit(HandFit fit) => {
  'asset': fit.asset,
  'width': fit.size.width,
  'height': fit.size.height,
  'x': fit.origin.dx,
  'y': fit.origin.dy,
  'dx': fit.extent.dx,
  'dy': fit.extent.dy,
  'capX': fit.cap.dx,
  'capY': fit.cap.dy,
};

HandFit? decodeHandFit(Object? data) {
  if (data is! Map || data['asset'] is! String) return null;
  double read(String key) => switch (data[key]) {
    final num n when n.isFinite => n.toDouble(),
    _ => double.nan,
  };
  final size = Size(read('width'), read('height'));
  final origin = Offset(read('x'), read('y'));
  final extent = Offset(read('dx'), read('dy'));
  final cap = Offset(read('capX'), read('capY'));
  if (!size.isFinite ||
      size.isEmpty ||
      size.longestSide > 16384 ||
      !origin.isFinite ||
      !extent.isFinite ||
      !cap.isFinite ||
      origin.dx.abs() > size.width * 2 ||
      origin.dy.abs() > size.height * 2 ||
      extent.dx.abs() < size.width * .2 ||
      extent.dx.abs() > size.width * 3 ||
      extent.dy < size.height * .2 ||
      extent.dy > size.height * 3 ||
      cap.dx < 0 ||
      cap.dx > size.width ||
      cap.dy < 0 ||
      cap.dy > size.height) {
    return null;
  }
  return (
    asset: data['asset'] as String,
    size: size,
    origin: origin,
    extent: extent,
    cap: cap,
  );
}
