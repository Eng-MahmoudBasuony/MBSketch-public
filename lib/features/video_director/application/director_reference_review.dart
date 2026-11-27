import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

/// Transport supports one image. Keep the actual candidate at its original
/// review size and place the complete reference beside it, never over it.
/// This temporary contact sheet owns only its decoded image and recorder.
Future<Uint8List> directorReferenceReviewImage(
  Image candidate,
  Uint8List reference,
) async {
  final codec = await instantiateImageCodec(reference);
  try {
    final style = (await codec.getNextFrame()).image;
    try {
      final width = candidate.width.toDouble();
      final height = candidate.height.toDouble();
      final scale = math.min(width / style.width, height / style.height);
      final referenceSize = Size(style.width * scale, style.height * scale);
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawColor(const Color(0xffffffff), BlendMode.src);
      canvas.drawImageRect(
        style,
        Rect.fromLTWH(0, 0, style.width.toDouble(), style.height.toDouble()),
        Rect.fromLTWH(
          (width - referenceSize.width) / 2,
          (height - referenceSize.height) / 2,
          referenceSize.width,
          referenceSize.height,
        ),
        Paint()..filterQuality = FilterQuality.high,
      );
      canvas.drawImage(candidate, Offset(width, 0), Paint());
      final picture = recorder.endRecording();
      try {
        final sheet = await picture.toImage(
          candidate.width * 2,
          candidate.height,
        );
        try {
          final bytes = (await sheet.toByteData(format: ImageByteFormat.png))!;
          return bytes.buffer.asUint8List(
            bytes.offsetInBytes,
            bytes.lengthInBytes,
          );
        } finally {
          sheet.dispose();
        }
      } finally {
        picture.dispose();
      }
    } finally {
      style.dispose();
    }
  } finally {
    codec.dispose();
  }
}

const directorReferenceReviewContract =
    'The supplied image has TWO separate panels: LEFT is the user style '
    'reference only; RIGHT is the actual rendered candidate at its unchanged '
    '480px width. Review graphic IDs and factual claims ONLY on the RIGHT. '
    'Never copy the LEFT subject or treat its text as evidence. Compare visible '
    'line texture, material shading, palette, typography hierarchy and level of '
    'meaningful detail. A paper background alone is not a style match. Reject '
    'crude placeholder icons, unrelated stock symbols, empty generic cards or '
    'flat outlines when the reference contains rich recognisable objects. '
    'Adapt the style to the narrated real files, tools and devices; do not '
    'demand photographs when the reference is a drawing. Native readable code '
    'and editable labels may retain precise typography. Read every essential '
    'relationship statement on the RIGHT as actually displayed: reject reversed '
    'subject/object meaning, ambiguous mixed RTL/LTR text, clipped words or '
    'directions that contradict the speech even when each word is present. '
    'Return referenceStyle with explicit observations from BOTH panels. '
    'Approve only if style, meaningful subject detail and text direction all '
    'pass. Any rejection must also appear in the top-level issues.';

const directorReferenceReviewSchema = {
  'type': 'object',
  'additionalProperties': false,
  'required': ['approved', 'referenceTraits', 'candidateEvidence', 'issues'],
  'properties': {
    'approved': {'type': 'boolean'},
    'referenceTraits': {
      'type': 'array',
      'minItems': 2,
      'maxItems': 8,
      'items': {'type': 'string', 'maxLength': 600},
    },
    'candidateEvidence': {
      'type': 'array',
      'minItems': 2,
      'maxItems': 8,
      'items': {'type': 'string', 'maxLength': 600},
    },
    'issues': {
      'type': 'array',
      'maxItems': 12,
      'items': {'type': 'string', 'maxLength': 600},
    },
  },
};

/// Validate evidence/decision consistency before it can request a correction.
/// Missing or contradictory output is a protocol failure, never approval.
bool hasValidDirectorReferenceReview(Object? value, List<dynamic> issues) {
  if (value is! Map || value['approved'] is! bool) {
    return false;
  }
  bool texts(Object? input, int minimum, int maximum) =>
      input is List &&
      input.length >= minimum &&
      input.length <= maximum &&
      input.every((v) => v is String && v.trim().isNotEmpty && v.length <= 600);
  if (!texts(value['referenceTraits'], 2, 8) ||
      !texts(value['candidateEvidence'], 2, 8) ||
      !texts(value['issues'], 0, 12)) {
    return false;
  }
  final failures = value['issues'] as List;
  return value['approved'] == true
      ? failures.isEmpty
      : failures.isNotEmpty && failures.every(issues.contains);
}
