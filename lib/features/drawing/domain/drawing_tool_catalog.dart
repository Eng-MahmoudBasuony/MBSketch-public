import 'drawing_stroke.dart';

/// Presentation metadata is independent of pointer state and path generation.
enum DoodleCategory {
  underlines('Underlines'),
  arrows('Arrows'),
  frames('Frames & brackets'),
  accents('Marks & accents'),
  shading('Shading & texture');

  const DoodleCategory(this.label);
  final String label;
}

class DoodlePreset {
  const DoodlePreset(this.tool, this.label, this.category);
  final DrawingTool tool;
  final String label;
  final DoodleCategory category;
}

/// Single source for category navigation, labels, thumbnails and future presets.
abstract final class DrawingToolCatalog {
  static const basicTools = [
    DrawingTool.select,
    DrawingTool.freehand,
    DrawingTool.line,
    DrawingTool.arrow,
    DrawingTool.rectangle,
    DrawingTool.ellipse,
  ];
  static const presets = [
    DoodlePreset(
      DrawingTool.singleUnderline,
      'Swooping underline',
      DoodleCategory.underlines,
    ),
    DoodlePreset(
      DrawingTool.doubleUnderline,
      'Double underline',
      DoodleCategory.underlines,
    ),
    DoodlePreset(
      DrawingTool.wavyUnderline,
      'Wavy underline',
      DoodleCategory.underlines,
    ),
    DoodlePreset(
      DrawingTool.flourish,
      'Looping flourish',
      DoodleCategory.underlines,
    ),
    DoodlePreset(
      DrawingTool.zigzag,
      'Zigzag underline',
      DoodleCategory.underlines,
    ),
    DoodlePreset(
      DrawingTool.curvedArrow,
      'Curved arrow',
      DoodleCategory.arrows,
    ),
    DoodlePreset(
      DrawingTool.ovalRing,
      'Loose oval ring',
      DoodleCategory.frames,
    ),
    DoodlePreset(DrawingTool.bracket, 'Bottom bracket', DoodleCategory.frames),
    DoodlePreset(DrawingTool.underbrace, 'Underbrace', DoodleCategory.frames),
    DoodlePreset(DrawingTool.corners, 'Corner frame', DoodleCategory.frames),
    DoodlePreset(DrawingTool.emphasis, 'Emphasis rays', DoodleCategory.accents),
    DoodlePreset(DrawingTool.checkmark, 'Checkmark', DoodleCategory.accents),
    DoodlePreset(DrawingTool.cross, 'Cross mark', DoodleCategory.accents),
    DoodlePreset(DrawingTool.spiral, 'Spiral', DoodleCategory.accents),
    DoodlePreset(DrawingTool.hatching, 'Hatching', DoodleCategory.shading),
    DoodlePreset(
      DrawingTool.scribble,
      'Scribble ground',
      DoodleCategory.shading,
    ),
  ];
  static DoodlePreset? preset(DrawingTool tool) {
    for (final preset in presets) {
      if (preset.tool == tool) return preset;
    }
    return null;
  }

  static String label(DrawingTool tool) =>
      preset(tool)?.label ??
      switch (tool) {
        DrawingTool.select => 'Select and move',
        DrawingTool.freehand => 'Freehand pen',
        DrawingTool.line => 'Draw line',
        DrawingTool.arrow => 'Draw arrow',
        DrawingTool.rectangle => 'Draw rectangle',
        DrawingTool.ellipse => 'Draw ellipse',
        _ => tool.name,
      };
  static List<DoodlePreset> inCategory(DoodleCategory category) =>
      List.unmodifiable(presets.where((preset) => preset.category == category));
}

String drawingToolLabel(DrawingTool tool) => DrawingToolCatalog.label(tool);
