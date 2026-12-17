import 'dart:convert';
import 'dart:typed_data';

import '../../../core/document/domain/project.dart';
import '../domain/contracts/saved_font_store.dart';

/// Use existing project files first. Reading a sibling never imports or
/// installs it. An unavailable optional file must not block the base face.
class FontFamilyCatalog {
  const FontFamilyCatalog(
    this.project,
    this.library,
    this.device,
    this.readDevice,
  );
  final Iterable<Graphic> project;
  final SavedFontStore library;
  final Future<List<(String, String)>> Function() device;
  final Future<Uint8List> Function(String path) readDevice;

  Iterable<String> _embedded() sync* {
    for (final layer in project) {
      if (layer.text == null) continue;
      yield layer.fontData ?? '';
      yield layer.languageFonts.arabic.data;
      yield layer.languageFonts.english.data;
      for (final variant in layer.fontVariants.faces.values) {
        yield variant.data;
      }
    }
  }

  Stream<Uint8List> files(String family) async* {
    for (final data in _embedded().where((s) => s.isNotEmpty).toSet()) {
      if (data.length > 44739244) continue;
      try {
        yield base64Decode(data);
      } on FormatException {
        continue;
      }
    }
    try {
      for (final font in await library.list()) {
        try {
          yield await library.load(font);
        } on Exception {
          continue;
        }
      }
    } on Exception {
      /* The device catalog is independent. */
    }

    // Narrow disk reads. Metadata, not the filename, decides membership.
    String compact(String s) =>
        s.toLowerCase().replaceAll(RegExp(r'[\s._-]'), '');
    final prefix = compact(family);
    if (prefix.isEmpty) return;
    try {
      for (final (name, path) in await device()) {
        if (!compact(name).startsWith(prefix)) continue;
        try {
          yield await readDevice(path);
        } on Exception {
          continue;
        }
      }
    } on Exception {
      return;
    }
  }
}
