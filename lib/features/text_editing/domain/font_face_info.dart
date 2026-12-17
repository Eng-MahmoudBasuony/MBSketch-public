import 'dart:typed_data';

/// Read the typographic family before the legacy style-linked family.
/// Use bounded table views so an invalid optional sibling cannot break editing.
class FontFaceInfo {
  const FontFaceInfo(this.family, this.weight, this.italic, this.width);
  final String family;
  final int weight, width;
  final bool italic;

  static FontFaceInfo? read(Uint8List bytes) {
    try {
      final file = ByteData.sublistView(bytes);
      final count = file.getUint16(4);
      if (count > 512) return null;
      ByteData? table(String tag) {
        for (int i = 0; i < count; i++) {
          final pos = 12 + 16 * i;
          if (String.fromCharCodes(bytes.sublist(pos, pos + 4)) != tag) {
            continue;
          }
          final offset = file.getUint32(pos + 8);
          return ByteData.sublistView(
            bytes,
            offset,
            offset + file.getUint32(pos + 12),
          );
        }
        return null;
      }

      final names = table('name'), os = table('OS/2');
      if (names == null ||
          os == null ||
          table('glyf') == null && table('CFF ') == null) {
        return null;
      }
      final family = _family(names);
      if (family == null || family.isEmpty) return null;
      final flags = os.getUint16(62);
      final weight = os.getUint16(4);
      if (weight < 1 || weight > 1000) return null;
      return FontFaceInfo(family, weight, flags & 0x201 != 0, os.getUint16(6));
    } on RangeError {
      return null;
    }
  }

  static String? _family(ByteData names) {
    final count = names.getUint16(2), storage = names.getUint16(4);
    if (count > 4096) return null;
    String? best;
    var priority = -1;
    for (var i = 0; i < count; i++) {
      final pos = 6 + i * 12;
      final platform = names.getUint16(pos), id = names.getUint16(pos + 6);
      if ((platform != 0 && platform != 3) || (id != 1 && id != 16)) continue;
      final score =
          (id == 16 ? 2 : 0) + (names.getUint16(pos + 4) == 0x409 ? 1 : 0);
      if (score <= priority) continue;
      final length = names.getUint16(pos + 8),
          offset = storage + names.getUint16(pos + 10);
      if (length == 0 || length > 512 || length.isOdd) continue;
      best = String.fromCharCodes([
        for (var j = 0; j < length; j += 2) names.getUint16(offset + j),
      ]).trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
      priority = score;
    }
    return best;
  }

  int? score(FontFaceInfo base, bool bold, bool slanted) {
    if (family != base.family || width != base.width || (!slanted && italic)) {
      return null;
    }
    if (bold && weight < 600 || !bold && weight >= 600) return null;
    return (weight - (bold ? 700 : 400)).abs() + (slanted != italic ? 1000 : 0);
  }
}
