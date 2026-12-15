import '../../../core/document/domain/project.dart';

Graphic drawing(
  String source,
  String label,
  double x,
  double y,
  double width,
  double height, {
  double delay = .08,
  double duration = 1,
}) => Graphic(
  name: label,
  svg: source,
  x: x,
  y: y,
  width: width,
  height: height,
  delay: delay,
  duration: duration,
);

Graphic text(
  String value,
  double x,
  double y,
  double width,
  double height, {
  double size = 28,
  int color = 0xff141820,
  bool bold = false,
  double delay = .08,
  double duration = .65,
}) => Graphic(
  name: value,
  text: value,
  font: 'Noto Sans',
  fontSize: size,
  bold: bold,
  color: color,
  x: x,
  y: y,
  width: width,
  height: height,
  delay: delay,
  duration: duration,
);

String svg(double width, double height, String body) =>
    '<svg xmlns="http://www.w3.org/2000/svg" width="$width" height="$height" viewBox="0 0 $width $height">$body</svg>';
