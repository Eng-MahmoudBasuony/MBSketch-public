import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui';

import '../../../../core/document/domain/project.dart';
import '../../../../core/rendering/local_trace_svg.dart';
import '../processing/artwork_completion_pixels.dart';

// Eight decoded four-megapixel targets bound source storage to 128 MiB.
const completionBatchLimit = 8;
// Bound retained draft PNG and serialized SVG data, independently of jobs.
const completionDraftByteLimit = 32 * 1024 * 1024;

typedef RepairSource = ({Graphic graphic, Size size, Uint8List original});

/// Validate the entire selection before editing. Count both the retained source
/// and the trace against the same limit for completion and separation.
Future<List<RepairSource>> loadRepairSources(
  List<Graphic> graphics, {
  required bool Function() active,
}) async {
  if (graphics.isEmpty ||
      graphics.length > completionBatchLimit ||
      graphics.map((g) => g.id).toSet().length != graphics.length) {
    throw const FormatException('Invalid repair selection');
  }
  if (graphics.fold<int>(
        0,
        (sum, graphic) => sum + (graphic.svg?.length ?? 0),
      ) >
      completionDraftByteLimit) {
    throw const FormatException('Repair draft exceeds size limit');
  }

  final items = <RepairSource>[];
  var retained = 0;
  for (final graphic in graphics) {
    if (!active()) return const [];
    final item = await _loadSource(graphic);
    retained += item.original.length + (graphic.svg?.length ?? 0);
    if (retained > completionDraftByteLimit) {
      throw const FormatException('Repair draft exceeds size limit');
    }
    items.add(item);
  }
  return items;
}

Future<RepairSource> _loadSource(Graphic graphic) async {
  final source = graphic.sourceJson['FlutterReferenceSource'];
  if (graphic.locked ||
      !graphic.visible ||
      graphic.text != null ||
      source is! Map ||
      source['png'] is! String) {
    throw const FormatException(
      'Select visible, unlocked reference images only.',
    );
  }
  final crop = source['crop'];
  if (crop is! List || crop.length != 4 || crop.any((v) => v is! num)) {
    throw const FormatException('Invalid reference image crop.');
  }
  final region = Rect.fromLTWH(
    (crop[0] as num).toDouble(),
    (crop[1] as num).toDouble(),
    (crop[2] as num).toDouble(),
    (crop[3] as num).toDouble(),
  );
  if (!validRepairRegion(region)) {
    throw const FormatException('Invalid reference image crop.');
  }
  if ((source['png'] as String).length > completionEncodedLimit * 4 ~/ 3 + 4) {
    throw const FormatException('Repair image exceeds the size limit');
  }
  final image = await decodeCompletionImage(
    base64Decode(source['png'] as String),
  );
  try {
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    final width = (image.width * region.width).round().clamp(1, image.width);
    final height = (image.height * region.height).round().clamp(
      1,
      image.height,
    );
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(
        region.left * image.width,
        region.top * image.height,
        region.width * image.width,
        region.height * image.height,
      ),
      Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
      Paint(),
    );
    final picture = recorder.endRecording();

    late final Image cutout;
    try {
      if (!supportsLocalTraceRepair(graphic.svg ?? '', width, height)) {
        throw const FormatException('Unsupported repair trace');
      }
      cutout = await picture.toImage(width, height);
    } finally {
      picture.dispose();
    }
    try {
      return (
        graphic: graphic,
        size: Size(width.toDouble(), height.toDouble()),
        original: await encodeCompletionImage(cutout),
      );
    } finally {
      cutout.dispose();
    }
  } finally {
    image.dispose();
  }
}
