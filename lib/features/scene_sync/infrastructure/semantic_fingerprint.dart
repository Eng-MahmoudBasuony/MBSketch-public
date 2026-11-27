import 'dart:convert';

import 'package:crypto/crypto.dart';

// Semantic prompts are inputs too: improved direction must not reuse old links.
const sceneDirectionRevision = 8;

/// Runs in a worker: content and geometry invalidate vision links; committed
/// ordering and timing do not. Audio and script identities are included.
String semanticFingerprint(Map<String, dynamic> input) =>
    sha256.convert(utf8.encode(jsonEncode(_canonical(input)))).toString();

Object? _canonical(Object? value) {
  if (value is Map<String, dynamic>) {
    final keys = value.keys.toList()..sort();
    return {for (final key in keys) key: _canonical(value[key])};
  }
  if (value is List) return value.map(_canonical).toList();
  return value;
}
