import 'dart:ui';

/// Named document-space compositions, independent of asset IDs and UI theme.
const technicalLayoutSize = Size(960, 540);
const technicalCanvasMessage =
    'Technical teaching styles currently require a 16:9 canvas.';
bool supportsTechnicalCanvas(Size canvas) =>
    canvas.width.isFinite &&
    canvas.height.isFinite &&
    canvas.width > 0 &&
    canvas.height > 0 &&
    (canvas.aspectRatio - technicalLayoutSize.aspectRatio).abs() < .000001;

class TechnicalLabelLayout {
  static const minimumSourceSize = 20.0;
  // Four 3-unit connector strokes remain a visible six-pixel gap at review.
  static const connectorTextGap = 12.0;
  // Reserve the text gap, full arrowhead and the existing source-side inset.
  static const sourceAsideGap = 48.0;
  // Bundled Arabic label outlines need about 1.377 line boxes per font unit
  // across two lines. Reserve 1.4, while final fitting still uses actual ink.
  static const twoLineHeight = minimumSourceSize * 2 * 1.4;
}

class TechnicalPageLayout {
  static const board = Rect.fromLTWH(0, 0, 960, 540);
  // Seven pixels of ink-safe top margin at the 480px review size. Keep the
  // title band bottom fixed so window and underline geometry stays unchanged.
  static const title = Rect.fromLTRB(40, 14, 920, 66);
  static const caption = Rect.fromLTWH(716, 70, 220, 23);
  static const underlineStart = Offset(300, 73);
  static const underlineEnd = Offset(660, 73);
}

class TechnicalWindowLayout {
  static const headerHeight = 34.0;
  static const dotRadius = 5.5;
  static const dotPitch = 19.0;
  static const headerRule = 0xffd4d9dc;
  static const preferredTabWidth = 274.0;
  static const tabTextInset = 65.0;
  static const tabRightMargin = 22.0;
}

class TechnicalFileLayout {
  // Guidance only: actual font metrics and annotation clearance decide whether
  // the complete supplied source fits. Neither mode rewrites source to fit.
  static const compactSourceLineGuide = 6;
  static const contextSourceLineGuide = 11;
  static const treeLabelWidth = 138.0;
  static const treeLabelFontSize = 20.0;
  static const editor = Rect.fromLTWH(28, 101, 904, 422);
  static const wideEditor = editor;
  static const sidebar = Rect.fromLTWH(32, 138, 190, 380);
  static const projectName = Rect.fromLTWH(62, 148, 150, 30);
  static const treeTop = 192.0;
  static const treePitch = 43.0;
  static const treeSelection = Rect.fromLTWH(33, 0, 188, 37);
  static const source = Rect.fromLTWH(237, 151, 676, 357);
  static const wideSource = Rect.fromLTWH(35, 185, 890, 320);
  static const wideNumbers = Rect.fromLTWH(8, 185, 19, 320);
  static const rightNotes = Rect.fromLTWH(682, 183, 233, 282);
  // Match the existing right-note paper inset and two-line allocation.
  static const annotationRightInset = 18.0;
  static const annotationHeight = 86.0;
  static const footerNotes = Rect.fromLTWH(250, 420, 650, 88);
}

class TechnicalCodeLayout {
  static const editor = Rect.fromLTWH(164, 108, 630, 316);
  static const source = Rect.fromLTWH(179, 154, 599, 265);
  static const output = Rect.fromLTWH(300, 448, 492, 80);
  static const outputLabel = Rect.fromLTWH(317, 452, 454, 27);
  static const outputSource = Rect.fromLTWH(317, 480, 454, 45);
  static const rightNote = Rect.fromLTWH(802, 170, 145, 112);
  static const leftNote = Rect.fromLTWH(14, 319, 146, 92);
}

class TechnicalDeviceLayout {
  static const shadow = Rect.fromLTWH(72, 95, 258, 414);
  static const phone = Rect.fromLTWH(66, 89, 258, 414);
  static const bezel = Rect.fromLTWH(70, 93, 250, 406);
  static const screen = Rect.fromLTWH(77, 101, 236, 390);
  static const notch = Rect.fromLTWH(141, 101, 108, 21);
  static const speaker = Rect.fromLTWH(174, 106, 44, 3);
  static const camera = Rect.fromLTWH(229, 106, 6, 6);
  static const menu = Rect.fromLTWH(96, 140, 15, 10);
  static const app = Rect.fromLTWH(95, 167, 199, 38);
  static const section = Rect.fromLTWH(95, 208, 199, 29);
  static const rows = Rect.fromLTWH(92, 241, 206, 162);
  static const rowGap = 8.0;
  static const button = Rect.fromLTWH(92, 424, 206, 46);
  static const home = Rect.fromLTWH(143, 479, 106, 4);
  static const detail = Rect.fromLTWH(425, 170, 507, 254);
  static const detailApp = Rect.fromLTWH(447, 196, 463, 67);
  static const detailButton = Rect.fromLTWH(447, 286, 463, 105);
  static const detailButtonLabel = Rect.fromLTWH(468, 316, 421, 57);
  static const explanation = Rect.fromLTWH(476, 456, 440, 49);
  static const fullCaption = Rect.fromLTWH(82, 508, 236, 30);
  static const detailCaption = Rect.fromLTWH(436, 508, 486, 30);
}

class TechnicalDiagnosticLayout {
  static const terminal = Rect.fromLTWH(28, 121, 904, 181);
  static const diagnostic = Rect.fromLTWH(49, 170, 862, 78);
  static const filename = Rect.fromLTWH(49, 259, 862, 39);
  // Two Arabic line boxes at the existing 20-unit minimum need 56 units.
  // This uses one unit of the existing gap, without moving source panels.
  static const explanation = Rect.fromLTWH(
    245,
    314,
    665,
    TechnicalLabelLayout.twoLineHeight,
  );
  static const before = Rect.fromLTWH(28, 375, 426, 155);
  static const after = Rect.fromLTWH(506, 375, 426, 155);
  static const beforeLabel = Rect.fromLTWH(45, 380, 390, 34);
  static const afterLabel = Rect.fromLTWH(523, 380, 390, 34);
  static const beforeSource = Rect.fromLTWH(45, 416, 392, 112);
  static const afterSource = Rect.fromLTWH(523, 416, 392, 112);
}
