import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import '../../scene_sync/domain/sync_document.dart';
import '../../scene_sync/domain/sync_scheduler.dart';

const directorDetailKey = 'FlutterDirectorSpeechDetail';
// Review defaults, not empirically established learning thresholds. Never shrink
// text to squeeze a callout into space that cannot support this mobile view.
const directorDetailReviewWidth = 480.0;
const directorDetailTextPixels = 16.0;
const directorDetailGapEm = .2;
const directorDetailPaddingEm = .3;
const directorDetailFramePaddingEm = .2;
const directorDetailRelationGapEm = .75;
const directorDetailMaxItems = 3;
// A typographic list marker separates wrapped items without inventing content.
const directorDetailItemPrefix = '• ';
const directorDetailMaxTermLength = 32;
const directorDetailMaxPhraseSeconds = 12.0;
const directorDetailMaxWordSpan = 20;
const directorDetailMinimumHold = 2.0;
const directorDetailGridColumns = 120;
const directorDetailMaxGridCells = 26000;

/// A compact, explicitly spoken relationship. The model selects word indices,
/// never supplies replacement lettering, code or OCR guesses.
class DirectorDetailQuote {
  DirectorDetailQuote(SpeechTranscript transcript, Map<String, dynamic> args) {
    final first = args['firstWord'], last = args['lastWord'];
    final items = args['detailWords'];
    if (first is! int ||
        last is! int ||
        items is! List ||
        items.isEmpty ||
        items.length > directorDetailMaxItems ||
        items.any((v) => v is! int) ||
        first < 0 ||
        last >= transcript.words.length ||
        last <= first ||
        last - first > directorDetailMaxWordSpan) {
      throw const FormatException('Invalid automatic direction plan.');
    }
    indices = List<int>.unmodifiable([first, ...items.cast<int>()]);
    if (indices.last != last ||
        indices.indexed.any(
          (e) =>
              e.$2 < first ||
              e.$2 > last ||
              (e.$1 > 0 && e.$2 <= indices[e.$1 - 1]),
        )) {
      throw const FormatException('Invalid automatic direction plan.');
    }
    words = List.unmodifiable(indices.map((i) => transcript.words[i]));
    if (words.any(
          (w) =>
              w.text.trim().isEmpty ||
              w.text.length > directorDetailMaxTermLength ||
              w.text.contains(RegExp(r'[\r\n]')) ||
              !w.start.isFinite ||
              !w.end.isFinite ||
              w.start < 0 ||
              w.end <= w.start ||
              !w.confidence.isFinite ||
              w.confidence < WhiteboardSyncPolicy.confidenceReviewThreshold ||
              w.confidence > 1,
        ) ||
        words.map((w) => w.text.toLowerCase()).toSet().length != words.length ||
        words.last.end - words.first.start > directorDetailMaxPhraseSeconds) {
      throw const FormatException('Invalid automatic direction plan.');
    }
  }
  late final List<int> indices;
  late final List<SpeechWord> words;
}

/// Compact heading-to-list first, then a vertical alternative. Every item has
/// its own row; a wrapped inline list was ambiguous in the actual mobile review.
/// Positions use actual native glyph sizes without reducing the review font.
List<({Size size, List<Offset> positions, int rows})> directorDetailLayouts(
  List<Size> glyphs, {
  required double gap,
  required double padding,
  required double relationGap,
  required bool rtl,
  required bool headingRtl,
}) {
  if (glyphs.length < 2 ||
      glyphs.length > directorDetailMaxItems + 1 ||
      !gap.isFinite ||
      !padding.isFinite ||
      !relationGap.isFinite ||
      relationGap < 0 ||
      gap < 0 ||
      padding < 0 ||
      glyphs.any((s) => s.isEmpty || !s.width.isFinite || !s.height.isFinite)) {
    return const [];
  }
  final itemWidth = glyphs.skip(1).map((s) => s.width).reduce(math.max);
  final itemHeight =
      glyphs.skip(1).fold<double>(0, (v, s) => v + s.height) +
      gap * (glyphs.length - 2);
  final rowHeight = math.max(glyphs.first.height, itemHeight);
  final width = glyphs.first.width + relationGap + itemWidth;
  final compact = <Offset>[
    Offset(
      rtl ? padding + itemWidth + relationGap : padding,
      padding + (rowHeight - glyphs.first.height) / 2,
    ),
  ];
  var y = padding + (rowHeight - itemHeight) / 2;
  for (final size in glyphs.skip(1)) {
    compact.add(
      Offset(
        rtl
            ? padding + itemWidth - size.width
            : padding + glyphs.first.width + relationGap,
        y,
      ),
    );
    y += size.height + gap;
  }
  final verticalWidth = math.max(glyphs.first.width, itemWidth);
  final vertical = <Offset>[
    Offset(
      headingRtl ? padding + verticalWidth - glyphs.first.width : padding,
      padding,
    ),
  ];
  y = padding + glyphs.first.height + relationGap;
  for (final size in glyphs.skip(1)) {
    vertical.add(
      Offset(rtl ? padding + verticalWidth - size.width : padding, y),
    );
    y += size.height + gap;
  }
  return List.unmodifiable([
    (
      size: Size(width + 2 * padding, rowHeight + 2 * padding),
      positions: List<Offset>.unmodifiable(compact),
      rows: glyphs.length - 1,
    ),
    (
      size: Size(verticalWidth + 2 * padding, y - gap + padding),
      positions: List<Offset>.unmodifiable(vertical),
      rows: glyphs.length,
    ),
  ]);
}

/// Conservative whole-cell coverage and a summed-area table bound preparation.
/// The callback tests the shared ink masks, including filled cards and rotations.
/// No canvas coordinates or board-specific exceptions are persisted.
Rect? placeDirectorDetail({
  required Size canvas,
  required Size card,
  required Offset relatedPoint,
  required bool Function(Offset point, double radius) occupied,
  required bool Function() active,
}) {
  if (canvas.isEmpty ||
      card.isEmpty ||
      !canvas.width.isFinite ||
      !canvas.height.isFinite ||
      !card.width.isFinite ||
      !card.height.isFinite ||
      !relatedPoint.dx.isFinite ||
      !relatedPoint.dy.isFinite) {
    return null;
  }
  final step = math.max(
    canvas.width / directorDetailGridColumns,
    math.sqrt(canvas.width * canvas.height / directorDetailMaxGridCells),
  );
  final columns = (canvas.width / step).floor(),
      rows = (canvas.height / step).floor();
  final w = (card.width / step).ceil(), h = (card.height / step).ceil();
  if (w + 2 > columns || h + 2 > rows) return null;
  final stride = columns + 1;
  final sums = Int32List(stride * (rows + 1));
  for (var y = 0; y < rows; y++) {
    if (!active()) throw const FormatException('stale_project');
    var row = 0;
    for (var x = 0; x < columns; x++) {
      if (occupied(
        Offset((x + .5) * step, (y + .5) * step),
        step / math.sqrt2,
      )) {
        row++;
      }
      sums[(y + 1) * stride + x + 1] = sums[y * stride + x + 1] + row;
    }
  }
  Rect? best;
  var distance = double.infinity;
  for (var y = 1; y + h < rows; y++) {
    for (var x = 1; x + w < columns; x++) {
      final count =
          sums[(y + h) * stride + x + w] -
          sums[y * stride + x + w] -
          sums[(y + h) * stride + x] +
          sums[y * stride + x];
      if (count != 0) continue;
      final candidate = Rect.fromLTWH(
        x * step,
        y * step,
        card.width,
        card.height,
      );
      final score = (candidate.center - relatedPoint).distanceSquared;
      if (score < distance) {
        best = candidate;
        distance = score;
      }
    }
  }
  return best;
}
