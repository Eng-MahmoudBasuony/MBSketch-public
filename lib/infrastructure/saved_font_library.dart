import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:glyph_path/glyph_path.dart' as glyph;
import 'package:shared_preferences/shared_preferences.dart';

import 'saved_font_cache.dart';

class SavedFont {
  const SavedFont({
    required this.id,
    required this.name,
    required this.fileName,
  });

  final String id;
  final String name;
  final String fileName;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'fileName': fileName,
  };

  static SavedFont? fromJson(Object? value) {
    if (value is! Map) return null;
    final id = value['id'], name = value['name'], fileName = value['fileName'];
    if (id is! String || name is! String || fileName is! String) return null;
    return SavedFont(id: id, name: name, fileName: fileName);
  }
}

class SavedFontLibrary {
  SavedFontLibrary({
    this.preferences,
    this.readBytes = readSavedFont,
    this.writeBytes = writeSavedFont,
    this.deleteBytes = deleteSavedFont,
  });

  static const _manifestKey = 'mbsketch.saved-fonts.v1';
  static const maxBytes = 32 * 1024 * 1024;

  final SharedPreferencesAsync? preferences;
  SharedPreferencesAsync get _store => preferences ?? SharedPreferencesAsync();
  final Future<Uint8List?> Function(String) readBytes;
  final Future<void> Function(String, Uint8List) writeBytes;
  final Future<void> Function(String) deleteBytes;

  Future<List<SavedFont>> list() async {
    final raw = await _store.getString(_manifestKey);
    if (raw == null) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      final entries = decoded
          .map(SavedFont.fromJson)
          .whereType<SavedFont>()
          .toList();
      entries.sort(
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );
      return entries;
    } on FormatException {
      return [];
    }
  }

  Future<SavedFont> save(String fileName, Uint8List bytes) async {
    if (!_isSupportedFont(bytes)) {
      throw const FormatException('Unsupported font file.');
    }
    final id = sha256.convert(bytes).toString();
    final cleanFileName = fileName.split(RegExp(r'[/\\]')).last.trim();
    final name = cleanFileName
        .replaceFirst(RegExp(r'\.(ttf|otf)$', caseSensitive: false), '')
        .trim();
    final entry = SavedFont(
      id: id,
      name: name.isEmpty ? 'Imported font' : name,
      fileName: cleanFileName.isEmpty ? '$id.font' : cleanFileName,
    );
    final current = await list();
    if (!current.any((font) => font.id == id)) {
      await writeBytes(id, bytes);
      await _writeManifest([...current, entry]);
    }
    return current.where((font) => font.id == id).firstOrNull ?? entry;
  }

  Future<Uint8List> load(SavedFont font) async {
    final bytes = await readBytes(font.id);
    if (bytes == null || !_isSupportedFont(bytes)) {
      throw const FormatException('Saved font is unavailable.');
    }
    return bytes;
  }

  Future<void> remove(SavedFont font) async {
    final remaining = (await list())
        .where((item) => item.id != font.id)
        .toList();
    await _writeManifest(remaining);
    await deleteBytes(font.id);
  }

  Future<void> _writeManifest(List<SavedFont> fonts) => _store.setString(
    _manifestKey,
    jsonEncode(fonts.map((font) => font.toJson()).toList()),
  );

  static bool _isSupportedFont(Uint8List bytes) {
    if (bytes.length < 12 || bytes.length > maxBytes) return false;
    final signature = String.fromCharCodes(bytes.take(4));
    final supported =
        signature == 'OTTO' ||
        signature == 'true' ||
        signature == 'typ1' ||
        (bytes[0] == 0 && bytes[1] == 1 && bytes[2] == 0 && bytes[3] == 0);
    if (!supported) return false;
    try {
      glyph.Font.parse(bytes);
      return true;
    } catch (_) {
      return false;
    }
  }
}
