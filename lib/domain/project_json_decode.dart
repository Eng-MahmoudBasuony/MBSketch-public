import 'dart:convert';

// A decode-scoped table, never a process cache. Large repeated embedded SVG,
// font and audio strings occur when a lesson returns to an earlier board.
const projectSharedStringMinimumLength = 64 * 1024;
const projectSharedStringLimit = 512;

/// Preserve JSON values exactly while sharing repeated immutable large strings.
/// Small values and object keys keep the standard decoder's behavior. The table
/// borrows parsed strings and is released with this synchronous decode call.
List<String> projectSharedStrings(Object? source) {
  final values = <String>{};
  void visit(Object? value) {
    if (values.length >= projectSharedStringLimit) return;
    if (value is String && value.length >= projectSharedStringMinimumLength) {
      values.add(value);
    } else if (value is Map) {
      for (final item in value.values) {
        visit(item);
      }
    } else if (value is List) {
      for (final item in value) {
        visit(item);
      }
    }
  }

  visit(source);
  return List.unmodifiable(values);
}

dynamic decodeProjectJson(
  String source, {
  Iterable<String> sharedValues = const [],
}) {
  if (source.length < projectSharedStringMinimumLength) {
    return jsonDecode(source);
  }
  final shared = <String, String>{};
  for (final value in sharedValues) {
    if (shared.length >= projectSharedStringLimit) break;
    if (value.length >= projectSharedStringMinimumLength) shared[value] = value;
  }
  return jsonDecode(
    source,
    reviver: (key, value) {
      if (value is! String || value.length < projectSharedStringMinimumLength) {
        return value;
      }
      final existing = shared[value];
      if (existing != null) return existing;
      if (shared.length < projectSharedStringLimit) shared[value] = value;
      return value;
    },
  );
}
