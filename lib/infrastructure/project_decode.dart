import 'package:flutter/foundation.dart';

/// Small settings/snapshots retain their inexpensive completion behavior.
/// O(1) UTF-16 length avoids encoding large JSON on the UI isolate just to size it.
const projectDecodeInlineLimit = 64 * 1024;

/// Decoders must be pure and return transferable data, never dart:ui resources.
/// Native compute runs the parser in an isolate; on web it remains on the UI.
Future<T> decodeProjectInput<T>(
  String text,
  T Function(String) decode, {
  required String debugLabel,
}) async {
  if (text.length <= projectDecodeInlineLimit) return decode(text);
  return compute(decode, text, debugLabel: debugLabel);
}
