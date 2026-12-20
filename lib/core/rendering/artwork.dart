import 'contour_ink.dart';
import 'arabic_strokes.dart';
import 'letter_strokes.dart';
import 'paint_reveal.dart';
import 'stroke_route.dart';
import 'stroke_reveal.dart';

import 'package:flutter/foundation.dart' show compute;

import '../document/domain/drawing_hands.dart';

import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:xml/xml.dart';
import 'package:crypto/crypto.dart';
import 'package:glyph_path/glyph_path.dart' as glyph;
import 'package:glyph_path_flutter/glyph_path_flutter.dart';

import '../document/domain/project.dart';
import '../document/domain/raster_artwork.dart';
import '../document/domain/image_element.dart';
import '../document/domain/code_text.dart';
import 'svg_contours.dart';
import 'svg_wpf_joins.dart';
import 'svg_flattened_path.dart';
import 'svg_stroke_lengths.dart';
import 'svg_paint.dart';
import 'local_trace_svg.dart';
import 'text/shaped_text.dart';
import 'text/wpf_text_contours.dart';
export 'svg_contours.dart';

part 'prepared_artwork.dart';
part 'artwork_store.dart';
part 'raster_paint.dart';
part 'hand_assets.dart';
part 'text_artwork.dart';
part 'svg_artwork.dart';
part 'local_svg_artwork.dart';

String _writingSuffix(Graphic g) {
  final guide = writingGuide(g);
  return guide == null ? '' : ':$guide';
}
