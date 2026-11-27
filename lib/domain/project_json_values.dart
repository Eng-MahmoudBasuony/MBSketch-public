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

Map<String, dynamic> freezeSource(Map<String, dynamic> source) =>
    Map.unmodifiable(source.map((k, v) => MapEntry(k, _freeze(v))));
dynamic _freeze(dynamic value) => value is Map
    ? Map<String, dynamic>.unmodifiable(
        value.map((k, v) => MapEntry(k.toString(), _freeze(v))),
      )
    : value is List
    ? List.unmodifiable(value.map(_freeze))
    : value;
