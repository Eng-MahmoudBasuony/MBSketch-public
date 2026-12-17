import 'dart:convert';
import 'dart:typed_data';

import '../../../../core/document/domain/project.dart';
import '../../../../core/rendering/text/language_fonts.dart';
import '../font_face_info.dart';

typedef FamilyFiles = Stream<Uint8List> Function(String family);

/// Resolve only requested styles. The renderer never consults a device catalog.
class ResolveFontVariants {
  const ResolveFontVariants(this.files);
  final FamilyFiles files;

  Future<Graphic> call(Graphic g) async {
    final text = g.text ?? '';
    final split = g.languageFonts;
    final scripts = split.enabled ? graphicFontPositions(g, text) : null;
    final runs = resolveTextRuns(
      text,
      g.formatRuns,
      bold: g.bold,
      italic: g.italic,
    );
    final requested = <bool?, Set<(bool, bool)>>{};
    for (final run in runs) {
      if (!run.bold && !run.italic) continue;
      for (var i = run.start; i < run.start + run.length; i++) {
        if (text[i].trim().isEmpty) continue;
        (requested[scripts?[i]] ??= {}).add((run.bold, run.italic));
      }
    }
    final output = <String, FontVariant>{};
    for (final entry in requested.entries) {
      final script = entry.key;
      final data = switch (script) {
        null => g.fontData,
        true => split.arabic.data,
        false => split.english.data,
      };
      if (data == null || data.isEmpty) continue;
      final base = FontFaceInfo.read(base64Decode(data));
      if (base == null) continue;
      final scores = <String, int>{};
      void consider(Uint8List bytes) {
        final info = FontFaceInfo.read(bytes);
        if (info == null) return;
        String? encoded;
        for (final (bold, italic) in entry.value) {
          final key = FontVariants.key(script, bold, italic);
          final score = info.score(base, bold, italic);
          if (score == null || score >= (scores[key] ?? 9999)) continue;
          scores[key] = score;
          final face = encoded ??= base64Encode(bytes);
          output[key] = (data: face == data ? '' : face, italic: info.italic);
        }
      }

      consider(base64Decode(data));
      for (final face in g.fontVariants.faces.values) {
        if (face.data.isNotEmpty) consider(base64Decode(face.data));
      }
      bool complete() =>
          scores.length == entry.value.length &&
          scores.values.every((v) => v == 0);
      if (!complete()) {
        await for (final bytes in files(base.family)) {
          consider(bytes);
          if (complete()) break;
        }
      }
    }
    final result = FontVariants(output);
    return result == g.fontVariants ? g : g.copyWith(fontVariants: result);
  }
}
