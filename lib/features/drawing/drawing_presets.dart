import 'dart:math' as math;
import 'dart:ui';

import 'drawing_stroke.dart';

/// Lightweight normalized centerlines, reused by picker, draft and saved SVG.
class DrawingPresets {
  DrawingPresets._();
  static void trace(
    DrawingTool tool,
    Rect rect, {
    double headScale = 1,
    required void Function(Offset) move,
    required void Function(Offset) line,
    required void Function(Offset, Offset, Offset) cubic,
  }) {
    // Normalized templates share the same commands for draft and saved ink.
    // A horizontal drag still gets a visible natural height.
    final width = math.max(rect.width, math.min(40.0, rect.height * .2));
    final height = math.max(rect.height, math.min(40.0, rect.width * .2));
    Offset at(double x, double y) =>
        Offset(rect.left + x * width, rect.top + y * height);
    void m(double x, double y) => move(at(x, y));
    void l(double x, double y) => line(at(x, y));
    void c(double x1, double y1, double x2, double y2, double x3, double y3) =>
        cubic(at(x1, y1), at(x2, y2), at(x3, y3));
    switch (tool) {
      case DrawingTool.doubleUnderline:
        m(0, .55);
        c(.3, .2, .7, 0, 1, .05);
        m(.02, .95);
        c(.35, .6, .7, .4, 1, .45);
      case DrawingTool.flourish:
        m(0, .75);
        c(.25, .1, .4, .85, .6, .5);
        c(.9, 0, .5, -.15, .55, .4);
        c(.6, 1.1, .8, .85, 1, .4);
      case DrawingTool.scribble:
        m(.7, .05);
        c(.3, -.05, -.1, .4, .1, .55);
        c(.35, .8, 1.1, .4, .95, .3);
        c(.75, -.05, -.1, .65, .05, .8);
        c(.3, 1.1, 1.1, .7, 1, .55);
        c(.8, .25, .2, .75, .15, .95);
        c(.4, 1.05, .85, .9, .95, .8);
      case DrawingTool.curvedArrow:
        m(0, 1);
        c(.5, .95, .8, .5, 1, 0);
        m(1 - .22 * headScale, .12 * headScale);
        l(1, 0);
        l(1 - .02 * headScale, .4 * headScale);
      case DrawingTool.emphasis:
        m(.15, .9);
        l(0, .3);
        m(.5, .65);
        c(.48, .4, .52, .2, .5, 0);
        m(.8, .9);
        l(1, .25);
      case DrawingTool.underbrace:
        m(0, 0);
        c(0, .7, .15, .5, .35, .55);
        c(.45, .55, .47, .75, .5, 1);
        c(.53, .75, .55, .55, .65, .55);
        c(.85, .5, 1, .7, 1, 0);
      case DrawingTool.singleUnderline:
        m(0, .9);
        c(.35, .25, .7, .1, 1, .15);
      case DrawingTool.wavyUnderline:
        m(0, .6);
        c(.15, 0, .3, 0, .5, .6);
        c(.7, 1.2, .85, 1.2, 1, .6);
      case DrawingTool.zigzag:
        m(0, 1);
        l(.25, .15);
        l(.2, .8);
        l(.5, .05);
        l(.45, .7);
        l(.75, 0);
        l(.7, .6);
        l(1, .05);
      case DrawingTool.hatching:
        for (var i = 0; i < 8; i++) {
          final x = i / 10;
          m(x, 1);
          l(x + .3, 0);
        }
      case DrawingTool.ovalRing:
        m(.75, .05);
        c(.2, -.1, -.15, .6, .15, .9);
        c(.55, 1.2, 1.15, .5, .95, .2);
        c(.7, -.2, -.1, .4, .05, .75);
        c(.2, 1.05, .65, 1.05, .85, .85);
      case DrawingTool.bracket:
        m(0, 0);
        c(0, .8, .05, 1, .15, 1);
        l(.85, 1);
        c(.95, 1, 1, .8, 1, 0);
      case DrawingTool.checkmark:
        m(0, .55);
        l(.3, 1);
        l(1, 0);
      case DrawingTool.cross:
        m(0, 0);
        l(1, 1);
        m(1, 0);
        l(0, 1);
      case DrawingTool.spiral:
        m(1, .15);
        c(.1, -.4, -.4, 1.3, .6, 1);
        c(1.3, .8, .9, -.1, .35, .25);
        c(0, .5, .4, .95, .65, .6);
        c(.8, .35, .35, .35, .45, .55);
      case DrawingTool.corners:
        m(.2, 0);
        l(0, 0);
        l(0, .25);
        m(.8, 0);
        l(1, 0);
        l(1, .25);
        m(1, .75);
        l(1, 1);
        l(.8, 1);
        m(.2, 1);
        l(0, 1);
        l(0, .75);
      default:
        break;
    }
  }
}
