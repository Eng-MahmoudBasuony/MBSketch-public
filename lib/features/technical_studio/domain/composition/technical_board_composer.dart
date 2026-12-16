import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Path, Size, Offset, Rect, TextDirection;

import '../../../../core/document/domain/code_text.dart';
import '../../../../core/document/domain/project.dart';
import '../../../../core/rendering/artwork.dart';
import '../../../../core/rendering/text/language_fonts.dart';
import '../../../../core/rendering/text/text_direction.dart';
import '../technical_board.dart';
import '../technical_board_geometry.dart';
import 'technical_surfaces.dart';

part 'technical_file_composition.dart';
part 'technical_code_composition.dart';
part 'technical_device_composition.dart';
part 'technical_diagnostic_composition.dart';
part 'technical_shapes.dart';
part 'technical_typography.dart';
part 'technical_editor_chrome.dart';
part 'technical_source_highlights.dart';

// Intentional document palette and reference-space layout, independent of the
// editor theme. Geometry scales with the destination canvas, never an asset ID.
const technicalInk = 0xff263238;
const technicalTeal = 0xff087f83;
const technicalGold = 0xffd2a039;
const technicalPaper = 0xfffcfcfa;
const technicalCodePixelsAt480 = 14.0;
// Dense file context has a separate review role. Exact source is retained;
// critical annotations remain larger, and long-line layouts still use 14px.
const technicalContextCodePixelsAt480 = 12.0;
const technicalReviewWidth = 480.0;
const technicalMinimumLabelSourceSize = TechnicalLabelLayout.minimumSourceSize;

class TechnicalLayoutFailure implements Exception {
  const TechnicalLayoutFailure(this.content, this.available, this.requiredSize);
  final String content;
  final Size available, requiredSize;
  @override
  String toString() => 'Technical content needs a shorter readable excerpt.';
}

class TechnicalFontFailure implements Exception {
  const TechnicalFontFailure(this.content, this.warnings);
  final String content;
  final List<String> warnings;
  @override
  String toString() => 'Technical text needs font review.';
}

/// Borrows the shared renderer; owns font-byte preparation only. It creates an
/// uncommitted ordinary Scene. Reference/Editor Cubits retain approval/history.
class TechnicalBoardComposer {
  TechnicalBoardComposer(this.art, {this.readFont = bundledFontBytes});
  final ArtworkStore art;
  final Future<Uint8List> Function(String) readFont;
  Future<(String, String)>? _fonts;

  Future<(String, String)> _loadFonts() async {
    final pending = _fonts ??= _readFonts();
    try {
      return await pending;
    } catch (_) {
      if (identical(_fonts, pending)) _fonts = null;
      rethrow;
    }
  }

  Future<(String, String)> _readFonts() async {
    final code = await readFont('assets/fonts/JetBrainsMono-Regular.ttf');
    final labels = await readFont('assets/fonts/Kalam-Bold.ttf');
    return (base64Encode(code), base64Encode(labels));
  }

  Future<Scene> compose(
    TechnicalBoard board,
    Size canvas, {
    required bool Function() active,
  }) async {
    if (!active()) throw const FormatException('stale_project');
    if (!supportsTechnicalCanvas(canvas)) {
      throw const FormatException(technicalCanvasMessage);
    }
    final fonts = await _loadFonts();
    if (!active()) throw const FormatException('stale_project');
    final builder = _BoardBuilder(art, fonts, board, active);
    builder.frame(
      TechnicalPageLayout.board,
      fill: technicalPaper,
      name: builder.t('Board', 'السبورة'),
      stroke: technicalPaper,
      duration: 0,
    );
    await builder.text(
      board.title,
      TechnicalPageLayout.title,
      size: 48,
      title: true,
      centered: true,
    );
    builder.line(
      TechnicalPageLayout.underlineStart,
      TechnicalPageLayout.underlineEnd,
      technicalTeal,
    );
    // All model-authored technical examples are explicitly illustrative. This
    // label cannot be suppressed by a model claiming its own source is verified.
    await builder.text(
      builder.t('Illustrative example', 'مثال توضيحي'),
      TechnicalPageLayout.caption,
      size: 20,
      color: 0xff637573,
    );
    switch (board.content) {
      case FileContent file:
        await builder.file(file);
      case CodeOutputContent code:
        await builder.codeOutput(code);
      case DeviceContent device:
        await builder.device(device);
      case DiagnosticContent diagnostic:
        await builder.diagnostic(diagnostic);
    }
    if (!active()) throw const FormatException('stale_project');
    final scale = math.min(
      canvas.width / technicalLayoutSize.width,
      canvas.height / technicalLayoutSize.height,
    );
    final origin = Offset(
      (canvas.width - technicalLayoutSize.width * scale) / 2,
      (canvas.height - technicalLayoutSize.height * scale) / 2,
    );
    return Scene(
      name: board.title,
      holdDuration: 2,
      sourceJson: {
        technicalBoardKey: {
          'version': 1,
          'kind': board.content.kind,
          'origin': 'illustrative',
          'canvas': [canvas.width, canvas.height],
        },
      },
      graphics: [
        for (final graphic in builder.graphics)
          graphic.copyWith(
            x: origin.dx + graphic.x * scale,
            y: origin.dy + graphic.y * scale,
            width: graphic.width * scale,
            height: graphic.height * scale,
          ),
      ],
    );
  }
}

class _BoardBuilder {
  _BoardBuilder(this.art, this.fonts, this.board, this.active);
  final ArtworkStore art;
  final (String, String) fonts;
  final TechnicalBoard board;
  final bool Function() active;
  final graphics = <Graphic>[];
  bool get arabic => paragraphDirection(board.title) == TextDirection.rtl;
  String t(String english, String ar) => arabic ? ar : english;
  String _hex(int value) =>
      '#${(value & 0xffffff).toRadixString(16).padLeft(6, '0')}';
}
