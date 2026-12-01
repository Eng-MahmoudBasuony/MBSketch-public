import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' show Path;

import 'package:flutter/services.dart';

import '../../../core/document/domain/code_text.dart';
import '../../../core/document/domain/project.dart';
import '../../../core/rendering/artwork.dart';
import '../../../core/rendering/text/text_direction.dart';
import '../../../core/rendering/text/language_fonts.dart';
import '../domain/technical_board.dart';
import '../domain/technical_board_geometry.dart';
import 'technical_surfaces.dart';

part 'technical_file_composition.dart';
part 'technical_code_composition.dart';
part 'technical_device_composition.dart';
part 'technical_diagnostic_composition.dart';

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
  TechnicalBoardComposer(this.art);
  final ArtworkStore art;
  Future<(String, String)>? _fonts;
  Future<(String, String)> _loadFonts() => _fonts ??= () async {
    Future<String> load(String name) async => base64Encode(
      (await rootBundle.load('assets/fonts/$name.ttf')).buffer.asUint8List(),
    );
    return (await load('JetBrainsMono-Regular'), await load('Kalam-Bold'));
  }();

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

  Graphic frame(
    Rect rect, {
    required String name,
    int fill = 0xffffffff,
    int stroke = technicalInk,
    String? group,
    double radius = 12,
    double duration = .35,
  }) {
    final graphic = Graphic(
      name: name,
      groupId: group,
      x: rect.left,
      y: rect.top,
      width: rect.width,
      height: rect.height,
      duration: duration,
      svg:
          '<svg xmlns="http://www.w3.org/2000/svg" width="${rect.width}" height="${rect.height}" viewBox="0 0 ${rect.width} ${rect.height}"><rect x="2" y="2" width="${rect.width - 4}" height="${rect.height - 4}" rx="$radius" fill="${_hex(fill)}" stroke="${_hex(stroke)}" stroke-width="2.4"/></svg>',
    );
    graphics.add(graphic);
    return graphic;
  }

  void line(
    Offset from,
    Offset to,
    int color, {
    bool arrow = false,
    String? group,
  }) {
    final angle = math.atan2(to.dy - from.dy, to.dx - from.dx);
    final wings = [
      for (final turn in [-.5, .5])
        to - Offset(math.cos(angle + turn), math.sin(angle + turn)) * 12,
    ];
    final path = Path()
      ..moveTo(from.dx, from.dy)
      ..lineTo(to.dx, to.dy);
    if (arrow) {
      path
        ..moveTo(wings[0].dx, wings[0].dy)
        ..lineTo(to.dx, to.dy)
        ..lineTo(wings[1].dx, wings[1].dy);
    }
    final bounds = path.getBounds().inflate(1.5);
    final a = from - bounds.topLeft, b = to - bounds.topLeft;
    final localWings = [for (final point in wings) point - bounds.topLeft];
    graphics.add(
      Graphic(
        name: t(
          arrow ? 'Connector' : 'Underline',
          arrow ? 'سهم توضيحي' : 'خط توضيحي',
        ),
        groupId: group,
        x: bounds.left,
        y: bounds.top,
        width: bounds.width,
        height: bounds.height,
        duration: .25,
        svg:
            '<svg xmlns="http://www.w3.org/2000/svg" width="${bounds.width}" height="${bounds.height}"><g fill="none" stroke="${_hex(color)}" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"><line x1="${a.dx}" y1="${a.dy}" x2="${b.dx}" y2="${b.dy}"/>${arrow ? '<polyline points="${localWings[0].dx},${localWings[0].dy} ${b.dx},${b.dy} ${localWings[1].dx},${localWings[1].dy}"/>' : ''}</g></svg>',
      ),
    );
  }

  Graphic textGraphic(
    String value, {
    double size = 28,
    int color = technicalInk,
    bool title = false,
    CodeText? code,
    List<TextFormatRun> emphasis = const [],
    String? group,
    bool bold = false,
    TextLanguageFonts? languages,
  }) {
    // An English board may still contain an Arabic explanation. Never force
    // that text through the embedded Latin handwriting font.
    final handwriting =
        title && !arabic && !arabicFontPositions(value).contains(true);
    return Graphic(
      text: value,
      name: value,
      color: color,
      groupId: group,
      font: code != null
          ? 'JetBrains Mono'
          : handwriting
          ? 'Kalam'
          : 'Noto Sans',
      fontData: code != null
          ? fonts.$1
          : handwriting
          ? fonts.$2
          : null,
      fontSize: size,
      languageFonts:
          languages ??
          (code != null && arabicFontPositions(value).contains(true)
              ? TextLanguageFonts(
                  enabled: true,
                  english: TextFontFace(name: 'JetBrains Mono', data: fonts.$1),
                )
              : const TextLanguageFonts()),
      bold: bold,
      sourceJson: code?.metadata ?? const {},
      formatRuns: [...?code?.runs, ...emphasis],
      duration: math.min(2.0, math.max(.35, value.runes.length * .025)),
    );
  }

  Future<Graphic> text(
    String value,
    Rect rect, {
    double size = 28,
    int color = technicalInk,
    bool title = false,
    bool centered = false,
    CodeText? code,
    List<TextFormatRun> emphasis = const [],
    String? group,
    bool bold = false,
    TextLanguageFonts? languages,
    double minimumCodePixels = technicalCodePixelsAt480,
  }) async {
    if (!active()) throw const FormatException('stale_project');
    var graphic = textGraphic(
      value,
      size: size,
      color: color,
      title: title,
      code: code,
      emphasis: emphasis,
      group: group,
      bold: bold,
      languages: languages,
    );
    final artwork = await art.load(graphic);
    if (!active()) throw const FormatException('stale_project');
    final fit = checkedTextScale(
      graphic,
      artwork,
      rect.size,
      minimumCodePixels: code == null ? null : minimumCodePixels,
    );
    graphic = graphic.copyWith(
      x:
          rect.left +
          (centered ? (rect.width - artwork.size.width * fit) / 2 : 0),
      y: rect.top,
      width: artwork.size.width * fit,
      height: artwork.size.height * fit,
    );
    graphics.add(graphic);
    return graphic;
  }

  double checkedTextScale(
    Graphic graphic,
    Artwork artwork,
    Size available, {
    double? minimumCodePixels,
  }) {
    if (artwork.warnings.isNotEmpty || artwork.size.isEmpty) {
      throw TechnicalFontFailure(graphic.text!, artwork.warnings);
    }
    final fit = math.min(
      1.0,
      math.min(
        available.width / artwork.size.width,
        available.height / artwork.size.height,
      ),
    );
    if ((minimumCodePixels != null &&
            graphic.fontSize * fit / 2 < minimumCodePixels - .01) ||
        (minimumCodePixels == null &&
            graphic.fontSize * fit < technicalMinimumLabelSourceSize)) {
      throw TechnicalLayoutFailure(graphic.text!, available, artwork.size);
    }
    return fit;
  }

  Graphic surface(
    Rect rect, {
    required String name,
    required int fill,
    required int stroke,
    double radius = 12,
    String? group,
    double duration = .35,
  }) {
    final graphic = Graphic(
      name: name,
      groupId: group,
      x: rect.left,
      y: rect.top,
      width: rect.width,
      height: rect.height,
      duration: duration,
      svg: technicalSurfaceSvg(
        rect.size,
        fill: fill,
        stroke: stroke,
        radius: radius,
      ),
    );
    graphics.add(graphic);
    return graphic;
  }

  Graphic curve(
    Offset from,
    Offset to,
    int ink, {
    String? group,
    Offset? arrival,
    List<Offset> via = const [],
  }) {
    final shape = technicalConnector(from, to, ink, arrival: arrival, via: via);
    final graphic = Graphic(
      name: t('Connector', 'سهم توضيحي'),
      groupId: group,
      x: shape.bounds.left,
      y: shape.bounds.top,
      width: shape.bounds.width,
      height: shape.bounds.height,
      duration: .4,
      svg: shape.svg,
    );
    graphics.add(graphic);
    return graphic;
  }

  void trafficLights(Rect rect, String group) {
    for (final entry in [0xffef6c60, 0xffedbd43, 0xff68b97c].indexed) {
      frame(
        Rect.fromCircle(
          center: Offset(
            rect.left + 21 + entry.$1 * TechnicalWindowLayout.dotPitch,
            rect.top + TechnicalWindowLayout.headerHeight / 2,
          ),
          radius: TechnicalWindowLayout.dotRadius,
        ),
        name: t('Window control', 'زر النافذة'),
        fill: entry.$2,
        stroke: entry.$2,
        radius: TechnicalWindowLayout.dotRadius,
        group: group,
        duration: 0,
      );
    }
  }

  Future<void> editorWindow(
    Rect rect,
    String filename,
    String group, {
    double? sidebarWidth,
  }) async {
    surface(
      rect,
      name: filename,
      fill: 0xffeff0f1,
      stroke: technicalInk,
      group: group,
    );
    frame(
      Rect.fromLTWH(
        rect.left + 3,
        rect.top + TechnicalWindowLayout.headerHeight,
        rect.width - 6,
        rect.height - TechnicalWindowLayout.headerHeight - 3,
      ),
      name: filename,
      fill: 0xffffffff,
      stroke: 0xffffffff,
      radius: 2,
      group: group,
      duration: 0,
    );
    trafficLights(rect, group);
    final tabLeft = sidebarWidth == null
        ? rect.left + 86
        : rect.left + sidebarWidth + 3;
    final filenameArt = await art.load(
      textGraphic(filename, size: 23, bold: true),
    );
    final tabWidth = math.min(
      math.max(
        TechnicalWindowLayout.preferredTabWidth,
        filenameArt.size.width + TechnicalWindowLayout.tabTextInset,
      ),
      rect.right - tabLeft - TechnicalWindowLayout.tabRightMargin,
    );
    frame(
      Rect.fromLTWH(
        tabLeft,
        rect.top + 3,
        tabWidth,
        TechnicalWindowLayout.headerHeight - 3,
      ),
      name: filename,
      fill: 0xffffffff,
      stroke: 0xffd1d7da,
      radius: 2,
      group: group,
      duration: 0,
    );
    fileIcon(Rect.fromLTWH(tabLeft + 12, rect.top + 9, 13, 17), group);
    await text(
      filename,
      Rect.fromLTWH(
        tabLeft + 34,
        rect.top + 7,
        tabWidth - TechnicalWindowLayout.tabTextInset,
        26,
      ),
      size: 23,
      bold: true,
      group: group,
    );
    final close = Offset(tabLeft + tabWidth - 17, rect.top + 17);
    line(
      close - const Offset(4, 4),
      close + const Offset(4, 4),
      0xff899395,
      group: group,
    );
    line(
      close + const Offset(-4, 4),
      close + const Offset(4, -4),
      0xff899395,
      group: group,
    );
    line(
      Offset(rect.left + 3, rect.top + TechnicalWindowLayout.headerHeight),
      Offset(rect.right - 3, rect.top + TechnicalWindowLayout.headerHeight),
      TechnicalWindowLayout.headerRule,
      group: group,
    );
    line(
      Offset(tabLeft + 8, rect.top + TechnicalWindowLayout.headerHeight - 1),
      Offset(
        tabLeft + tabWidth - 8,
        rect.top + TechnicalWindowLayout.headerHeight - 1,
      ),
      technicalGold,
      group: group,
    );
  }

  void fileIcon(Rect rect, String group, {bool folder = false}) {
    if (folder) {
      final path =
          'M2,5 L${rect.width * .43},5 L${rect.width * .56},2 L${rect.width - 2},2 '
          'L${rect.width - 2},${rect.height - 2} L2,${rect.height - 2} Z';
      graphics.add(
        Graphic(
          name: t('Folder', 'مجلد'),
          groupId: group,
          x: rect.left,
          y: rect.top,
          width: rect.width,
          height: rect.height,
          duration: .2,
          svg:
              '<svg xmlns="http://www.w3.org/2000/svg" width="${rect.width}" height="${rect.height}">'
              '<path d="$path" fill="#d9e4e5" stroke="#879295" stroke-width="1.5"/></svg>',
        ),
      );
    } else {
      final fold = rect.width * .3;
      graphics.add(
        Graphic(
          name: t('File', 'ملف'),
          groupId: group,
          x: rect.left,
          y: rect.top,
          width: rect.width,
          height: rect.height,
          duration: .2,
          svg:
              '<svg xmlns="http://www.w3.org/2000/svg" width="${rect.width}" height="${rect.height}">'
              '<path d="M2,2 H${rect.width - fold} L${rect.width - 2},$fold V${rect.height - 2} H2 Z '
              'M${rect.width - fold},2 V$fold H${rect.width - 2}" fill="white" stroke="#637277" stroke-width="1.7"/></svg>',
        ),
      );
    }
  }

  Future<Graphic> codeBlock(
    CodeText code,
    Rect rect,
    String group, {
    bool numbers = true,
    List<TextFormatRun> emphasis = const [],
    double minimumCodePixels = technicalCodePixelsAt480,
  }) async {
    final lines = code.source.split('\n').length;
    final gutter = numbers ? 42.0 : 0.0;
    final graphic = await text(
      code.source,
      Rect.fromLTWH(
        rect.left + gutter,
        rect.top,
        rect.width - gutter,
        rect.height,
      ),
      size: technicalCodePixelsAt480 * 2,
      code: code,
      emphasis: emphasis,
      group: group,
      minimumCodePixels: minimumCodePixels,
    );
    if (numbers) {
      // The shared single-pen scheduler gives the final member of a phrase
      // group the remaining drawing window. Keep source after its supporting
      // line numbers so decorative context cannot consume the code's pen time.
      graphics.remove(graphic);
      final labels = [for (var i = 1; i <= lines; i++) '$i'].join('\n');
      await text(
        labels,
        Rect.fromLTWH(rect.left, rect.top, gutter - 10, rect.height),
        size: 28,
        code: CodeText(labels, CodeLanguage.plain),
        color: 0xff82908f,
        languages: graphic.languageFonts,
        group: group,
        minimumCodePixels: minimumCodePixels,
      );
      final numbersGraphic = graphics.removeLast();
      graphics.add(
        numbersGraphic.copyWith(
          width: numbersGraphic.width * graphic.height / numbersGraphic.height,
          height: graphic.height,
        ),
      );
      graphics.add(graphic);
    }
    return graphic;
  }

  Future<String> wrappedLabel(String value, Size available, double size) async {
    final lines = <String>[];
    var line = '';
    for (final word in value.split(RegExp(r'\s+'))) {
      final candidate = line.isEmpty ? word : '$line $word';
      // Labels are rendered as titles below; wrap using that exact font/style,
      // not a different font whose advances may choose incompatible breaks.
      final measured = await art.load(
        textGraphic(candidate, size: size, title: true),
      );
      if (!active()) throw const FormatException('stale_project');
      if (measured.warnings.isNotEmpty) {
        throw TechnicalFontFailure(value, measured.warnings);
      }
      if (line.isNotEmpty && measured.size.width > available.width) {
        lines.add(line);
        line = word;
      } else {
        line = candidate;
      }
    }
    if (line.isNotEmpty) lines.add(line);
    final wrapped = lines.join('\n');
    final graphic = textGraphic(wrapped, size: size, title: true);
    final measured = await art.load(graphic);
    if (!active()) throw const FormatException('stale_project');
    if (lines.length > 2) {
      throw TechnicalLayoutFailure(value, available, measured.size);
    }
    checkedTextScale(graphic, measured, available);
    return wrapped;
  }

  Future<Rect> sourceRangeRect(Graphic source, int start, int length) async {
    final value = source.text!;
    if (start < 0 || length <= 0 || start + length > value.length) {
      throw const FormatException('Invalid source annotation');
    }
    final quote = value.substring(start, start + length);
    final lineStart = start == 0 ? 0 : value.lastIndexOf('\n', start - 1) + 1;
    final row = value.substring(0, start).split('\n').length - 1;
    final prefix = value.substring(lineStart, start);
    Future<double> advance(String part) async {
      if (part.isEmpty) return 0;
      final glyph = await art.load(
        textGraphic(
          part,
          code: CodeText(part, CodeLanguage.plain),
          languages: source.languageFonts,
        ),
      );
      return glyph.size.width;
    }

    final intrinsic = await art.load(source),
        scale = source.width / intrinsic.size.width;
    final left = await advance(prefix), right = await advance('$prefix$quote');
    final rowHeight = source.height / value.split('\n').length;
    return Rect.fromLTWH(
      source.x + left * scale,
      source.y + row * rowHeight,
      (right - left) * scale,
      rowHeight,
    );
  }

  Future<Rect> sourceQuoteRect(Graphic source, String quote) =>
      sourceRangeRect(source, source.text!.indexOf(quote), quote.length);

  Future<Rect> sourceLineRect(Graphic source, String quote) {
    final value = source.text!, offset = value.indexOf(quote);
    final start = offset == 0 ? 0 : value.lastIndexOf('\n', offset - 1) + 1;
    final newline = value.indexOf('\n', offset);
    final end = newline < 0 ? value.length : newline;
    return sourceRangeRect(source, start, end - start);
  }

  Future<List<Rect>> sourceLines(Graphic source) async {
    final result = <Rect>[], lines = source.text!.split('\n');
    final intrinsic = await art.load(source),
        scale = source.width / intrinsic.size.width;
    for (final entry in lines.indexed) {
      if (entry.$2.trim().isEmpty) continue;
      final lineArt = await art.load(
        textGraphic(
          entry.$2,
          code: CodeText(entry.$2, CodeLanguage.plain),
          languages: source.languageFonts,
        ),
      );
      result.add(
        Rect.fromLTWH(
          source.x,
          source.y + source.height / lines.length * entry.$1,
          lineArt.size.width * scale,
          source.height / lines.length,
        ),
      );
    }
    return result;
  }

  void sourceHighlight(
    Graphic source,
    Rect region,
    int ink, {
    required String group,
    bool wholeLine = false,
  }) {
    final target = wholeLine
        ? Rect.fromLTWH(
            source.x - 3,
            region.top,
            source.width + 6,
            region.height,
          )
        : region.inflate(3);
    // A teaching mark belongs to its explanatory phrase, after the source has
    // been drawn once. A translucent overlay preserves editable source ink;
    // an opaque background placed before source would appear prematurely.
    final local = target.deflate(1);
    graphics.add(
      Graphic(
        name: t('Source emphasis', 'تمييز الكود'),
        groupId: group,
        x: local.left,
        y: local.top,
        width: local.width,
        height: local.height,
        duration: .3,
        svg:
            '<svg xmlns="http://www.w3.org/2000/svg" width="${local.width}" height="${local.height}">'
            '<rect x="1" y="1" width="${local.width - 2}" height="${local.height - 2}" rx="4" '
            'fill="${_hex(ink)}" fill-opacity="0.12" stroke="${_hex(ink)}" stroke-opacity="0.4" stroke-width="1.4"/></svg>',
      ),
    );
  }
}
