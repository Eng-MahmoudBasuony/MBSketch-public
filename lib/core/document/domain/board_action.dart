import 'graphic.dart';

const boardArrowKey = 'MBSketchTransferArrowV1';
const boardKeepKey = 'MBSketchKeepV1';
const boardMoveKey = 'MBSketchMoveV1';

extension BoardAction on Graphic {
  bool get carried => sourceJson[boardKeepKey] is String;
  (String, String)? get route => switch (sourceJson[boardMoveKey]) {
    [String from, String to] when from != to => (from, to),
    _ => null,
  };
  bool get staticCarry => carried && route == null;
  bool get preDrawn => carried || route != null;
}
