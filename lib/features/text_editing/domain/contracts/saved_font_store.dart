import 'dart:typed_data';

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

abstract interface class SavedFontStore {
  static const maxBytes = 32 * 1024 * 1024;
  Future<List<SavedFont>> list();
  Future<SavedFont> save(String fileName, Uint8List bytes);
  Future<Uint8List> load(SavedFont font);
  Future<void> remove(SavedFont font);
}
