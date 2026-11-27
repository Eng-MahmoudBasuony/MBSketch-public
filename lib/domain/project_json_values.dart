import 'dart:collection';

// Shared compatibility primitives for portable project values.
String newId() => '${DateTime.now().microsecondsSinceEpoch}-${_sequence++}';
int _sequence = 0;
double number(dynamic value, [double fallback = 0]) =>
    value is num && value.isFinite ? value.toDouble() : fallback;
int indexValue(dynamic value, int length, [int fallback = 0]) =>
    value is int && value >= 0 && value < length ? value : fallback;

int parseColor(dynamic s, [int fallback = 0xff000000]) {
  if (s is! String) return fallback;
  var hex = s.replaceFirst('#', '');
  if (hex.length == 6) hex = 'ff$hex';
  return int.tryParse(hex, radix: 16) ?? fallback;
}

/// Identifies snapshots produced here and the shared empty const default.
/// An arbitrary caller-owned empty map is not safe: it may gain entries later.
bool isFrozenSource(Map<String, dynamic> source) =>
    source is _FrozenSourceMap || identical(source, const <String, dynamic>{});

/// Snapshot caller-owned JSON metadata once. Copy paths may pass the same
/// frozen maps/lists through many objects; preserve those identities instead
/// of repeatedly walking large nested source documents.
Map<String, dynamic> freezeSource(Map<String, dynamic> source) =>
    isFrozenSource(source)
    ? source
    : source.isEmpty
    ? const {}
    : _FrozenSourceMap(source);

class _FrozenSourceMap extends UnmodifiableMapView<String, dynamic> {
  _FrozenSourceMap(Map<String, dynamic> values)
    : super({
        for (final entry in values.entries) entry.key: _freeze(entry.value),
      });
}

class _FrozenSourceList extends UnmodifiableListView<dynamic> {
  _FrozenSourceList(List values)
    : super(values.map(_freeze).toList(growable: false));
}

dynamic _freeze(dynamic value) {
  if (value is _FrozenSourceMap || value is _FrozenSourceList) return value;
  if (value is Map) {
    return freezeSource({
      for (final entry in value.entries) entry.key.toString(): entry.value,
    });
  }
  return value is List ? _FrozenSourceList(value) : value;
}
