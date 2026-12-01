import 'dart:typed_data';

import '../../../../core/rendering/local_trace_svg.dart';
import '../../../../core/rendering/paint_writing.dart';

/// Replaceable platform recognition boundary; no generated text is committed.
abstract interface class ReferenceWritingRecognizer {
  Future<List<PaintWritingLine>> recognize(Uint8List sourcePng);
  Future<void> cancel();
}

/// Shared by new conversion and explicit repairs of previously approved traces.
Future<String> annotateReferenceWriting(
  String svg,
  Uint8List sourcePng,
  ReferenceWritingRecognizer recognizer,
) async => withLocalTraceWriting(svg, await recognizer.recognize(sourcePng));
