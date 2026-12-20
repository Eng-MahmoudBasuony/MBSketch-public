import '../drawing_style.dart';

typedef ScriptLine = ({String text, int layers});

/// Each spoken line owns consecutive layers in one storyboard scene.
final class VideoScript {
  VideoScript._(this.title, this.voice, this.scenes);
  final String title, voice;
  final List<List<ScriptLine>> scenes;
  static const invalid = EditFailure('INVALID_VIDEO_SCRIPT');
  static const maxLines = 24;
  static const maxCharacters = 2400;
  static const voices = ['Majed', 'Samantha'];

  factory VideoScript.parse(Object? raw, List storyboard) {
    if (raw is! Map || raw.length != 3 || !voices.contains(raw['voice'])) {
      throw invalid;
    }
    final title = _text(raw['title'], 80);
    final rows = raw['scenes'];
    if (rows is! List || rows.isEmpty || rows.length != storyboard.length) {
      throw invalid;
    }
    var count = 0, characters = 0;
    final scenes = <List<ScriptLine>>[];
    for (final (i, row) in rows.indexed) {
      final scene = storyboard[i];
      if (scene is! Map ||
          scene['layers'] is! List ||
          row is! List ||
          row.isEmpty) {
        throw invalid;
      }
      final lines = <ScriptLine>[];
      var total = 0;
      for (final item in row) {
        if (item is! Map || item.length != 2) throw invalid;
        final layers = item['layers'];
        final text = _text(item['text'], 280);
        characters += text.length;
        if (layers is! int ||
            layers < 1 ||
            layers > 24 ||
            ++count > maxLines ||
            characters > maxCharacters) {
          throw invalid;
        }
        total += layers;
        lines.add((text: text, layers: layers));
      }
      if (total != (scene['layers'] as List).length) throw invalid;
      scenes.add(List.unmodifiable(lines));
    }
    return VideoScript._(
      title,
      raw['voice'] as String,
      List.unmodifiable(scenes),
    );
  }

  static String _text(Object? value, int max) {
    if (value is! String ||
        value.trim().isEmpty ||
        value.length > max ||
        value.contains('[[') ||
        RegExp(r'[\x00-\x1f]').hasMatch(value)) {
      throw invalid;
    }
    return value.trim();
  }
}
